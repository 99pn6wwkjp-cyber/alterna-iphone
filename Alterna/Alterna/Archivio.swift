import Foundation
import Combine

struct Posposta: Codable, Equatable {
    var alarmId: String
    var until: Date
}

/// Dati salvati sul telefono (stessi campi della web app: primoMonday, alarms, dismissed, snooze).
struct DatiAlterna: Codable, Equatable {
    var primoMonday: String = LogicaTurni.primoLunediPredefinito
    var alarms: [Sveglia] = [Sveglia.nuova(id: "sveglia-5")]
    var dismissed: [String] = []
    var snooze: Posposta? = nil
}

@MainActor
final class Archivio: ObservableObject {
    static let chiave = "alterna-v1"

    @Published var dati: DatiAlterna {
        didSet { salva() }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let raw = defaults.data(forKey: Archivio.chiave),
           let letti = try? JSONDecoder.alterna.decode(DatiAlterna.self, from: raw) {
            dati = letti
        } else {
            dati = DatiAlterna()
        }
    }

    private func salva() {
        if let raw = try? JSONEncoder.alterna.encode(dati) {
            defaults.set(raw, forKey: Archivio.chiave)
        }
    }

    var primoMonday: String { dati.primoMonday }
    var sveglie: [Sveglia] { dati.alarms }

    var sveglieOrdinate: [Sveglia] {
        dati.alarms.sorted {
            if $0.minutiDelGiorno != $1.minutiDelGiorno { return $0.minutiDelGiorno < $1.minutiDelGiorno }
            return $0.label.localizedCompare($1.label) == .orderedAscending
        }
    }

    func invertiTurni() {
        dati.primoMonday = LogicaTurni.inverti(primoLunedi: dati.primoMonday, LogicaTurni.calendario())
    }

    func salvaSveglia(_ s: Sveglia) {
        var s = s
        let nome = s.label.trimmingCharacters(in: .whitespacesAndNewlines)
        s.label = nome.isEmpty ? "Sveglia" : nome
        if let i = dati.alarms.firstIndex(where: { $0.id == s.id }) {
            dati.alarms[i] = s
        } else {
            dati.alarms.append(s)
        }
    }

    func elimina(_ id: String) {
        var d = dati
        d.alarms.removeAll { $0.id == id }
        if d.snooze?.alarmId == id { d.snooze = nil }
        dati = d
    }

    func impostaAttiva(_ id: String, _ attiva: Bool) {
        guard let i = dati.alarms.firstIndex(where: { $0.id == id }) else { return }
        dati.alarms[i].enabled = attiva
    }

    func segnaFermata(_ chiave: String, adesso: Date = Date()) {
        let cal = LogicaTurni.calendario()
        var lista = dati.dismissed.filter { $0 != chiave }
        lista.append(chiave)
        let limite = cal.startOfDay(for: LogicaTurni.aggiungiGiorni(-3, a: adesso, cal))
        lista = lista.filter { k in
            let parti = k.split(separator: ":")
            guard parti.count >= 2 else { return true }
            let giorno = String(parti[1])
            guard giorno.count == 10 else { return true }
            return LogicaTurni.dataDaChiave(giorno, cal) >= limite
        }
        dati.dismissed = Array(lista.suffix(80))
    }

    func posponi(_ id: String, fino a: Date) {
        dati.snooze = Posposta(alarmId: id, until: a)
    }

    func annullaPosposta() {
        if dati.snooze != nil { dati.snooze = nil }
    }
}

extension JSONDecoder {
    static var alterna: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }
}

extension JSONEncoder {
    static var alterna: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        return e
    }
}

func chiaveSquillo(_ s: Sveglia, _ giorno: Date, _ cal: Calendar) -> String {
    "\(s.id):\(LogicaTurni.chiaveGiorno(giorno, cal)):\(LogicaTurni.oraTesto(s.hour, s.minute))"
}
