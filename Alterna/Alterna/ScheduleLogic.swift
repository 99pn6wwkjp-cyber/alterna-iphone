import Foundation

// Logica dei turni e del calendario di Alterna.
// Solo Foundation: lo stesso file viene compilato nell'app e nei test su Linux.
// Riproduce la logica della web app:
// - le settimane vanno da lunedì a domenica;
// - la settimana che inizia il lunedì di riferimento (predefinito 2027-01-04) è "primo turno" (giallo);
// - le settimane si alternano, anche all'indietro nel tempo;
// - "Inverti i turni" sposta il lunedì di riferimento di una settimana.

enum Turno: String, Codable, CaseIterable, Hashable {
    case primo
    case secondo

    var nome: String { self == .primo ? "Primo turno" : "Secondo turno" }
    var coloreNome: String { self == .primo ? "gialle" : "verdi" }
    var altro: Turno { self == .primo ? .secondo : .primo }
}

struct Sveglia: Codable, Equatable, Identifiable, Hashable {
    var id: String
    var hour: Int
    var minute: Int
    var label: String
    /// Turno nelle cui settimane la sveglia suona.
    var turno: Turno
    /// 7 valori, da lunedì (0) a domenica (6).
    var days: [Bool]
    var enabled: Bool

    static func nuova(id: String = UUID().uuidString) -> Sveglia {
        Sveglia(id: id, hour: 5, minute: 0, label: "Sveglia", turno: .primo,
                days: [true, true, true, true, true, false, false], enabled: true)
    }

    var minutiDelGiorno: Int { hour * 60 + minute }
}

/// Una singola occorrenza programmata.
struct Occorrenza: Equatable, Hashable {
    var svegliaID: String
    var data: Date
    var turno: Turno
    var label: String
    var hour: Int
    var minute: Int
}

enum LogicaTurni {
    static let primoLunediPredefinito = "2027-01-04"
    static let minutiPosponi = 9
    /// Finestra in cui la web app fa suonare una sveglia dopo l'orario (90 s).
    static let finestraSquillo: TimeInterval = 90

    static let giorniBrevi = ["Lu", "Ma", "Me", "Gi", "Ve", "Sa", "Do"]
    static let giorniLunghi = ["lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica"]

    /// Calendario gregoriano con settimana che inizia di lunedì, nel fuso indicato.
    static func calendario(fuso: TimeZone = .current) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuso
        c.locale = Locale(identifier: "it_IT")
        c.firstWeekday = 2
        return c
    }

    // MARK: - Date "yyyy-MM-dd"

    static func chiaveGiorno(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Come la web app: una chiave non valida torna al lunedì predefinito.
    static func dataDaChiave(_ s: String, _ cal: Calendar) -> Date {
        let parti = s.split(separator: "-", omittingEmptySubsequences: false)
        if parti.count == 3, parti[0].count == 4, parti[1].count == 2, parti[2].count == 2,
           let y = Int(parti[0]), let m = Int(parti[1]), let d = Int(parti[2]),
           parti.allSatisfy({ $0.allSatisfy({ $0.isNumber && $0.isASCII }) }) {
            var c = DateComponents()
            c.year = y; c.month = m; c.day = d; c.hour = 12
            if let data = cal.date(from: c) { return cal.startOfDay(for: data) }
        }
        if s != primoLunediPredefinito { return dataDaChiave(primoLunediPredefinito, cal) }
        return cal.startOfDay(for: Date())
    }

    // MARK: - Settimane

    /// Lunedì della settimana che contiene la data (a mezzanotte).
    static func lunedi(di data: Date, _ cal: Calendar) -> Date {
        let giorno = cal.startOfDay(for: data)
        let wd = cal.component(.weekday, from: giorno) // 1 = domenica
        let indietro = (wd + 5) % 7
        return aggiungiGiorni(-indietro, a: giorno, cal)
    }

    static func aggiungiGiorni(_ n: Int, a data: Date, _ cal: Calendar) -> Date {
        cal.date(byAdding: .day, value: n, to: data) ?? data
    }

    /// Numero di settimane (con segno) tra due lunedì. Usa i giorni di calendario, quindi non risente dell'ora legale.
    static func settimaneTra(_ a: Date, _ b: Date, _ cal: Calendar) -> Int {
        let giorni = cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
        return Int((Double(giorni) / 7.0).rounded())
    }

    static func turno(per data: Date, primoLunedi: String, _ cal: Calendar) -> Turno {
        let riferimento = lunedi(di: dataDaChiave(primoLunedi, cal), cal)
        let settimana = lunedi(di: data, cal)
        let n = settimaneTra(riferimento, settimana, cal)
        return ((n % 2) + 2) % 2 == 0 ? .primo : .secondo
    }

    /// "Inverti i turni": il riferimento avanza di una settimana.
    static func inverti(primoLunedi: String, _ cal: Calendar) -> String {
        let l = lunedi(di: dataDaChiave(primoLunedi, cal), cal)
        return chiaveGiorno(aggiungiGiorni(7, a: l, cal), cal)
    }

    /// Indice 0 = lunedì ... 6 = domenica.
    static func indiceGiorno(_ data: Date, _ cal: Calendar) -> Int {
        (cal.component(.weekday, from: data) + 5) % 7
    }

    static func stessoGiorno(_ a: Date, _ b: Date, _ cal: Calendar) -> Bool {
        cal.isDate(a, inSameDayAs: b)
    }

    // MARK: - Sveglie

    static func suona(_ s: Sveglia, il giorno: Date, primoLunedi: String, _ cal: Calendar) -> Bool {
        guard s.enabled, s.turno == turno(per: giorno, primoLunedi: primoLunedi, cal) else { return false }
        let i = indiceGiorno(giorno, cal)
        return i < s.days.count && s.days[i]
    }

    /// Orario della sveglia nel giorno indicato. Se quell'ora non esiste (cambio ora legale) usa l'ora valida successiva.
    static func orario(_ s: Sveglia, nel giorno: Date, _ cal: Calendar) -> Date {
        let inizio = cal.startOfDay(for: giorno)
        var c = cal.dateComponents([.year, .month, .day], from: inizio)
        c.hour = s.hour
        c.minute = s.minute
        c.second = 0
        if let d = cal.date(from: c), cal.component(.hour, from: d) == s.hour, cal.component(.minute, from: d) == s.minute,
           cal.isDate(d, inSameDayAs: inizio) {
            return d
        }
        let cercato = cal.date(bySettingHour: s.hour, minute: s.minute, second: 0, of: inizio,
                               matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward)
        return cercato ?? inizio
    }

    /// Prossima sveglia dopo "adesso", cercando nei 21 giorni successivi come la web app.
    static func prossima(sveglie: [Sveglia], adesso: Date, primoLunedi: String, _ cal: Calendar) -> Occorrenza? {
        var migliore: Occorrenza? = nil
        let oggi = cal.startOfDay(for: adesso)
        for a in 0..<21 {
            let giorno = aggiungiGiorni(a, a: oggi, cal)
            for s in sveglie where suona(s, il: giorno, primoLunedi: primoLunedi, cal) {
                let t = orario(s, nel: giorno, cal)
                if t <= adesso { continue }
                if migliore == nil || t < migliore!.data {
                    migliore = Occorrenza(svegliaID: s.id, data: t, turno: s.turno, label: s.label, hour: s.hour, minute: s.minute)
                }
            }
        }
        return migliore
    }

    /// Occorrenze future (strettamente dopo "adesso"), in ordine di tempo, entro "giorni" giorni e al massimo "limite".
    static func occorrenze(sveglie: [Sveglia], dopo adesso: Date, primoLunedi: String, giorni: Int, limite: Int, _ cal: Calendar) -> [Occorrenza] {
        var out: [Occorrenza] = []
        let oggi = cal.startOfDay(for: adesso)
        for a in 0..<max(0, giorni) {
            let giorno = aggiungiGiorni(a, a: oggi, cal)
            var delGiorno: [Occorrenza] = []
            for s in sveglie where suona(s, il: giorno, primoLunedi: primoLunedi, cal) {
                let t = orario(s, nel: giorno, cal)
                if t <= adesso { continue }
                delGiorno.append(Occorrenza(svegliaID: s.id, data: t, turno: s.turno, label: s.label, hour: s.hour, minute: s.minute))
            }
            delGiorno.sort { ($0.data, $0.label) < ($1.data, $1.label) }
            out.append(contentsOf: delGiorno)
            if out.count >= limite { break }
        }
        return Array(out.prefix(max(0, limite)))
    }

    /// Descrizione dei giorni come nella web app.
    static func descrizioneGiorni(_ days: [Bool]) -> String {
        if days.count >= 7 && days.prefix(7).allSatisfy({ $0 }) { return "Tutti i giorni" }
        let feriali = [true, true, true, true, true, false, false]
        if (0..<7).allSatisfy({ (days.count > $0 ? days[$0] : false) == feriali[$0] }) { return "Lun–Ven" }
        let scelti = (0..<7).filter { days.count > $0 && days[$0] }.map { giorniBrevi[$0] }
        return scelti.isEmpty ? "Nessun giorno" : scelti.joined(separator: " ")
    }

    static func oraTesto(_ h: Int, _ m: Int) -> String {
        String(format: "%02d:%02d", h, m)
    }

    /// Le 7 date della settimana che inizia dal lunedì indicato.
    static func settimana(da lunedi: Date, _ cal: Calendar) -> [Date] {
        (0..<7).map { aggiungiGiorni($0, a: lunedi, cal) }
    }

    /// Settimane (lunedì-domenica) che coprono il mese della data indicata.
    static func settimaneDelMese(_ data: Date, _ cal: Calendar) -> [[Date]] {
        let c = cal.dateComponents([.year, .month], from: data)
        var primo = DateComponents(); primo.year = c.year; primo.month = c.month; primo.day = 1; primo.hour = 12
        guard let inizioMese = cal.date(from: primo),
              let intervallo = cal.range(of: .day, in: .month, for: inizioMese) else { return [] }
        var ultimo = primo; ultimo.day = intervallo.count
        guard let fineMese = cal.date(from: ultimo) else { return [] }
        var corrente = lunedi(di: inizioMese, cal)
        let fine = lunedi(di: fineMese, cal)
        var out: [[Date]] = []
        while corrente <= fine {
            out.append(settimana(da: corrente, cal))
            corrente = aggiungiGiorni(7, a: corrente, cal)
        }
        return out
    }
}
