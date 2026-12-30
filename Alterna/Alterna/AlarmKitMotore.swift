import Foundation

#if canImport(AlarmKit)
import AlarmKit
import AppIntents
import SwiftUI

/// Dati aggiuntivi dell'allarme (nessuno: l'interfaccia di sistema basta).
@available(iOS 26.0, *)
struct AlternaMetadata: AlarmMetadata {}

/// Registro degli allarmi AlarmKit creati da Alterna, salvato sul telefono.
@available(iOS 26.0, *)
struct RegistroAlarmKit: Codable {
    struct Voce: Codable {
        var id: UUID
        var data: Date
        var svegliaID: String?
        var turno: Turno
        var titolo: String
        var prova: Bool
    }
    var voci: [Voce] = []

    static let chiave = "alterna-alarmkit-registro"

    static func leggi() -> RegistroAlarmKit {
        guard let d = UserDefaults.standard.data(forKey: chiave),
              let r = try? JSONDecoder.alterna.decode(RegistroAlarmKit.self, from: d) else { return RegistroAlarmKit() }
        return r
    }

    func salva() {
        if let d = try? JSONEncoder.alterna.encode(self) {
            UserDefaults.standard.set(d, forKey: RegistroAlarmKit.chiave)
        }
    }
}

/// "Posponi" sull'allarme di sistema: programma un nuovo allarme tra 9 minuti.
/// Non usa il conto alla rovescia di AlarmKit, che richiederebbe un'estensione widget.
@available(iOS 26.0, *)
struct PosponiSvegliaIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Posponi"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Allarme")
    var alarmID: String

    init() { alarmID = "" }
    init(alarmID: String) { self.alarmID = alarmID }

    func perform() async throws -> some IntentResult {
        await MotoreAlarmKit.posponi(alarmID: alarmID)
        return .result()
    }
}

/// "Ferma": ferma l'allarme di sistema.
@available(iOS 26.0, *)
struct FermaSvegliaIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Ferma"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Allarme")
    var alarmID: String

    init() { alarmID = "" }
    init(alarmID: String) { self.alarmID = alarmID }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) {
            try? AlarmManager.shared.stop(id: id)
        }
        return .result()
    }
}

@available(iOS 26.0, *)
enum MotoreAlarmKit {
    static var disponibile: Bool { true }

    static func statoPermesso() -> AlarmManager.AuthorizationState {
        AlarmManager.shared.authorizationState
    }

    static func chiediPermesso() async -> Bool {
        do {
            return try await AlarmManager.shared.requestAuthorization() == .authorized
        } catch {
            return false
        }
    }

    static func configurazione(titolo: String, turno: Turno, schedule: Alarm.Schedule, id: UUID, conPosponi: Bool) -> AlarmManager.AlarmConfiguration<AlternaMetadata> {
        let colore: Color = turno == .primo ? Color(red: 0.902, green: 0.702, blue: 0.145) : Color(red: 0.184, green: 0.620, blue: 0.408)
        let posponi = AlarmButton(text: "Posponi", textColor: .white, systemImageName: "zzz")
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            if conPosponi {
                alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: titolo),
                                                secondaryButton: posponi, secondaryButtonBehavior: .custom)
            } else {
                alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: titolo))
            }
        } else {
            let ferma = AlarmButton(text: "Ferma", textColor: .white, systemImageName: "stop.circle")
            if conPosponi {
                alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: titolo), stopButton: ferma,
                                                secondaryButton: posponi, secondaryButtonBehavior: .custom)
            } else {
                alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: titolo), stopButton: ferma)
            }
        }
        let attributi = AlarmAttributes<AlternaMetadata>(presentation: AlarmPresentation(alert: alert), metadata: AlternaMetadata(), tintColor: colore)
        let suono = AlertConfiguration.AlertSound.named(Pianificazione.nomeSuono(turno))
        return AlarmManager.AlarmConfiguration<AlternaMetadata>.alarm(
            schedule: schedule,
            attributes: attributi,
            stopIntent: FermaSvegliaIntent(alarmID: id.uuidString),
            secondaryIntent: conPosponi ? PosponiSvegliaIntent(alarmID: id.uuidString) : nil,
            sound: suono)
    }

    /// Programma un allarme a data fissa. Se il suono personalizzato non viene accettato riprova con quello di sistema.
    @discardableResult
    static func programma(id: UUID, data: Date, titolo: String, turno: Turno, conPosponi: Bool) async throws -> Bool {
        let schedule = Alarm.Schedule.fixed(data)
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: configurazione(titolo: titolo, turno: turno, schedule: schedule, id: id, conPosponi: conPosponi))
            return true
        } catch let errore as AlarmManager.AlarmError {
            throw errore
        } catch {
            // Riprova con il suono predefinito.
            let schedule2 = Alarm.Schedule.fixed(data)
            var cfg = configurazione(titolo: titolo, turno: turno, schedule: schedule2, id: id, conPosponi: conPosponi)
            cfg.sound = .default
            _ = try await AlarmManager.shared.schedule(id: id, configuration: cfg)
            return true
        }
    }

    static func riprogramma(dati: DatiAlterna, adesso: Date) async -> EsitoProgrammazione {
        var esito = EsitoProgrammazione()
        esito.motore = .alarmKit
        let stato = statoPermesso()
        esito.permessoDaChiedere = stato == .notDetermined
        esito.permessoNegato = stato == .denied
        esito.autorizzato = stato == .authorized

        let manager = AlarmManager.shared
        var registro = RegistroAlarmKit.leggi()
        let esistenti = (try? manager.alarms) ?? []
        let perID = Dictionary(esistenti.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        // Togli gli allarmi programmati non ancora suonati; lascia quelli che stanno suonando o posposti.
        var conservati: [RegistroAlarmKit.Voce] = []
        for v in registro.voci {
            guard let a = perID[v.id] else { continue } // già suonato e cancellato dal sistema
            if a.state == .scheduled && !v.prova && v.data > adesso {
                try? manager.cancel(id: v.id)
            } else if a.state == .scheduled && v.prova && v.data > adesso {
                conservati.append(v) // la prova resta
            } else if a.state != .scheduled {
                conservati.append(v)
            } else if v.data > adesso {
                conservati.append(v)
            }
        }
        registro.voci = conservati

        guard esito.autorizzato else {
            registro.salva()
            return esito
        }

        let cal = LogicaTurni.calendario()
        let voci = Pianificazione.voci(archivio: dati, adesso: adesso, limite: Pianificazione.massimoAlarmKit, cal: cal)
        var numero = 0
        var ultima: Date? = nil
        var limite = voci.count >= Pianificazione.massimoAlarmKit
        for v in voci {
            let id = UUID()
            do {
                try await programma(id: id, data: v.data, titolo: v.titolo, turno: v.turno, conPosponi: true)
                registro.voci.append(.init(id: id, data: v.data, svegliaID: v.svegliaID, turno: v.turno, titolo: v.titolo, prova: false))
                numero += 1
                ultima = v.data
            } catch {
                esito.errore = String(describing: error)
                if case AlarmManager.AlarmError.maximumLimitReached = error { limite = true }
                break
            }
        }
        registro.salva()
        esito.numeroProgrammate = numero
        esito.programmateFino = ultima
        esito.limiteRaggiunto = limite
        return esito
    }

    static func prova(tra secondi: TimeInterval, turno: Turno) async -> Bool {
        guard statoPermesso() == .authorized else { return false }
        let id = UUID()
        let data = Date().addingTimeInterval(secondi)
        do {
            try await programma(id: id, data: data, titolo: "Prova sveglia", turno: turno, conPosponi: false)
            var r = RegistroAlarmKit.leggi()
            r.voci.append(.init(id: id, data: data, svegliaID: nil, turno: turno, titolo: "Prova sveglia", prova: true))
            r.salva()
            return true
        } catch {
            return false
        }
    }

    static func posponi(alarmID: String) async {
        guard let id = UUID(uuidString: alarmID) else { return }
        try? AlarmManager.shared.stop(id: id)
        var registro = RegistroAlarmKit.leggi()
        let origine = registro.voci.first { $0.id == id }
        let turno = origine?.turno ?? .primo
        let titolo = origine?.titolo ?? "Sveglia"
        let nuovo = UUID()
        let quando = Date().addingTimeInterval(TimeInterval(LogicaTurni.minutiPosponi * 60))
        do {
            try await programma(id: nuovo, data: quando, titolo: titolo, turno: turno, conPosponi: true)
            registro.voci.removeAll { $0.id == id }
            registro.voci.append(.init(id: nuovo, data: quando, svegliaID: origine?.svegliaID, turno: turno, titolo: titolo, prova: false))
            registro.salva()
        } catch {
            // Se non si riesce a posporre, l'allarme resta fermato.
        }
    }
}
#endif
