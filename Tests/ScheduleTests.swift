import Foundation

var passati = 0
var falliti = 0
func verifica(_ cond: Bool, _ msg: @autoclosure () -> String, file: StaticString = #file, line: UInt = #line) {
    if cond { passati += 1 } else { falliti += 1; print("FALLITO: \(msg()) (riga \(line))") }
}

let roma = TimeZone(identifier: "Europe/Rome")!
let cal = LogicaTurni.calendario(fuso: roma)

func giorno(_ s: String, _ c: Calendar = cal) -> Date { LogicaTurni.dataDaChiave(s, c) }
func turno(_ s: String, _ primo: String = LogicaTurni.primoLunediPredefinito, _ c: Calendar = cal) -> Turno {
    LogicaTurni.turno(per: giorno(s, c), primoLunedi: primo, c)
}

// 1. Riferimento predefinito e confini settimana
verifica(LogicaTurni.primoLunediPredefinito == "2027-01-04", "riferimento predefinito")
verifica(turno("2027-01-04") == .primo, "4 gen 2027 primo")
verifica(turno("2027-01-10") == .primo, "10 gen 2027 domenica ancora primo")
verifica(turno("2027-01-11") == .secondo, "11 gen 2027 secondo")
verifica(turno("2026-12-28") == .secondo, "28 dic 2026 secondo")
verifica(turno("2027-01-03") == .secondo, "3 gen 2027 domenica secondo")
verifica(turno("2026-12-27") == .primo, "27 dic 2026 domenica primo")
verifica(turno("2026-12-21") == .primo, "21 dic 2026 primo")

// 2. Passaggio 2026 -> 2027: alternanza continua giorno per giorno
var precedente = turno("2026-11-30")
var cambi = 0
var d = giorno("2026-11-30")
for _ in 0..<120 {
    let prossimo = LogicaTurni.aggiungiGiorni(1, a: d, cal)
    let t = LogicaTurni.turno(per: prossimo, primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
    let lunedi = LogicaTurni.indiceGiorno(prossimo, cal) == 0
    if t != precedente { cambi += 1; verifica(lunedi, "cambio turno solo di lunedì: \(LogicaTurni.chiaveGiorno(prossimo, cal))") }
    precedente = t
    d = prossimo
}
verifica(cambi == 17, "cambi di turno attesi, trovati \(cambi)")

// 3. Settimana ISO 53 del 2026 (28 dic 2026 - 3 gen 2027) tutta secondo turno
for i in 0..<7 {
    let g = LogicaTurni.aggiungiGiorni(i, a: giorno("2026-12-28"), cal)
    verifica(LogicaTurni.turno(per: g, primoLunedi: LogicaTurni.primoLunediPredefinito, cal) == .secondo, "settimana 53 tutta secondo")
}

// 4. Ora legale: settimane a cavallo del 29 marzo e 25 ottobre 2026
for inizio in ["2026-03-23", "2026-03-30", "2026-10-19", "2026-10-26"] {
    let base = turno(inizio)
    for i in 0..<7 {
        let g = LogicaTurni.aggiungiGiorni(i, a: giorno(inizio), cal)
        verifica(LogicaTurni.turno(per: g, primoLunedi: LogicaTurni.primoLunediPredefinito, cal) == base, "settimana DST uniforme \(inizio)")
    }
    let dopo = LogicaTurni.aggiungiGiorni(7, a: giorno(inizio), cal)
    verifica(LogicaTurni.turno(per: dopo, primoLunedi: LogicaTurni.primoLunediPredefinito, cal) == base.altro, "settimana dopo DST alterna \(inizio)")
}
// Ora della sveglia nei giorni di cambio ora
let s5 = Sveglia.nuova(id: "x")
for g in ["2026-03-29", "2026-10-25", "2027-03-28", "2027-10-31"] {
    let t = LogicaTurni.orario(s5, nel: giorno(g), cal)
    verifica(cal.component(.hour, from: t) == 5 && cal.component(.minute, from: t) == 0, "05:00 locale il \(g)")
    verifica(LogicaTurni.chiaveGiorno(t, cal) == g, "stesso giorno \(g)")
}
// Ora inesistente (02:30 del 29 marzo 2026) -> spostata in avanti nello stesso giorno
var s2 = s5; s2.hour = 2; s2.minute = 30
let t2 = LogicaTurni.orario(s2, nel: giorno("2026-03-29"), cal)
verifica(LogicaTurni.chiaveGiorno(t2, cal) == "2026-03-29" && cal.component(.hour, from: t2) >= 3, "02:30 inesistente gestita")
// Ora ripetuta (02:30 del 25 ottobre 2026) -> una sola occorrenza
let t3 = LogicaTurni.orario(s2, nel: giorno("2026-10-25"), cal)
verifica(cal.component(.hour, from: t3) == 2 && cal.component(.minute, from: t3) == 30, "02:30 ripetuta")

// 5. Fusi diversi: stesso risultato di calendario
for nome in ["UTC", "America/New_York", "Pacific/Auckland", "Australia/Lord_Howe", "Asia/Kolkata"] {
    let c = LogicaTurni.calendario(fuso: TimeZone(identifier: nome)!)
    var dd = giorno("2026-01-01", c)
    var ok = true
    for _ in 0..<800 {
        let a = LogicaTurni.turno(per: dd, primoLunedi: LogicaTurni.primoLunediPredefinito, c)
        let b = LogicaTurni.turno(per: giorno(LogicaTurni.chiaveGiorno(dd, c)), primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
        if a != b { ok = false }
        dd = LogicaTurni.aggiungiGiorni(1, a: dd, c)
    }
    verifica(ok, "fuso \(nome) coerente")
}

// 6. Inverti i turni
let invertito = LogicaTurni.inverti(primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
verifica(invertito == "2027-01-11", "inversione -> \(invertito)")
verifica(turno("2027-01-04", invertito) == .secondo, "dopo inversione la settimana di riferimento è secondo")
let doppio = LogicaTurni.inverti(primoLunedi: invertito, cal)
verifica(turno("2027-01-04", doppio) == .primo, "doppia inversione torna come prima")

// 7. Sveglia predefinita: 05:00, primo turno, lun-ven
let def = Sveglia.nuova(id: "sveglia-5")
verifica(def.hour == 5 && def.minute == 0 && def.label == "Sveglia" && def.turno == .primo && def.enabled, "predefinita")
verifica(def.days == [true, true, true, true, true, false, false], "giorni predefiniti")
verifica(LogicaTurni.descrizioneGiorni(def.days) == "Lun–Ven", "Lun–Ven")
verifica(LogicaTurni.descrizioneGiorni(Array(repeating: true, count: 7)) == "Tutti i giorni", "Tutti i giorni")
verifica(LogicaTurni.descrizioneGiorni(Array(repeating: false, count: 7)) == "Nessun giorno", "Nessun giorno")
verifica(LogicaTurni.descrizioneGiorni([false, true, false, false, false, true, false]) == "Ma Sa", "Ma Sa")

// 8. Suona solo nel suo turno e nei giorni scelti
func alle(_ g: String, _ h: Int, _ m: Int) -> Date {
    var c = cal.dateComponents([.year, .month, .day], from: giorno(g)); c.hour = h; c.minute = m
    return cal.date(from: c)!
}
verifica(LogicaTurni.suona(def, il: giorno("2027-01-04"), primoLunedi: LogicaTurni.primoLunediPredefinito, cal), "lun primo suona")
verifica(!LogicaTurni.suona(def, il: giorno("2027-01-11"), primoLunedi: LogicaTurni.primoLunediPredefinito, cal), "lun secondo non suona")
verifica(!LogicaTurni.suona(def, il: giorno("2027-01-09"), primoLunedi: LogicaTurni.primoLunediPredefinito, cal), "sabato non suona")
var spenta = def; spenta.enabled = false
verifica(!LogicaTurni.suona(spenta, il: giorno("2027-01-04"), primoLunedi: LogicaTurni.primoLunediPredefinito, cal), "spenta non suona")
var secondo = def; secondo.turno = .secondo; secondo.id = "s2"
verifica(LogicaTurni.suona(secondo, il: giorno("2026-12-30"), primoLunedi: LogicaTurni.primoLunediPredefinito, cal), "secondo turno mercoledì 30 dic 2026")
verifica(!LogicaTurni.suona(secondo, il: giorno("2027-01-06"), primoLunedi: LogicaTurni.primoLunediPredefinito, cal), "secondo turno non suona settimana primo")

// 9. Prossima sveglia
let p1 = LogicaTurni.prossima(sveglie: [def], adesso: alle("2026-12-30", 12, 0), primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
verifica(p1.map { LogicaTurni.chiaveGiorno($0.data, cal) } == "2027-01-04", "prossima dopo 30 dic = 4 gen, trovato \(String(describing: p1))")
let p2 = LogicaTurni.prossima(sveglie: [secondo], adesso: alle("2026-12-30", 12, 0), primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
verifica(p2.map { LogicaTurni.chiaveGiorno($0.data, cal) } == "2026-12-31", "secondo turno: prossima 31 dic")
let p3 = LogicaTurni.prossima(sveglie: [def], adesso: alle("2027-01-04", 5, 0), primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
verifica(p3.map { LogicaTurni.chiaveGiorno($0.data, cal) } == "2027-01-05", "alle 05:00 in punto la prossima è domani")
let p4 = LogicaTurni.prossima(sveglie: [spenta], adesso: alle("2026-12-30", 12, 0), primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
verifica(p4 == nil, "spenta: nessuna prossima")

// 10. Occorrenze: ordine, limite, passaggio d'anno, entrambi i turni
let occ = LogicaTurni.occorrenze(sveglie: [def, secondo], dopo: alle("2026-12-30", 12, 0), primoLunedi: LogicaTurni.primoLunediPredefinito, giorni: 60, limite: 100, cal)
verifica(occ == occ.sorted { $0.data < $1.data }, "occorrenze ordinate")
verifica(Set(occ.map { $0.svegliaID }) == ["sveglia-5", "s2"], "entrambi i turni presenti")
let chiavi = occ.map { LogicaTurni.chiaveGiorno($0.data, cal) }
verifica(Array(chiavi.prefix(6)) == ["2026-12-31", "2027-01-01", "2027-01-04", "2027-01-05", "2027-01-06", "2027-01-07"], "prime occorrenze \(Array(chiavi.prefix(6)))")
verifica(occ.allSatisfy { $0.data > alle("2026-12-30", 12, 0) }, "tutte future")
let lim = LogicaTurni.occorrenze(sveglie: [def, secondo], dopo: alle("2026-12-30", 12, 0), primoLunedi: LogicaTurni.primoLunediPredefinito, giorni: 400, limite: 48, cal)
verifica(lim.count == 48, "limite 48")
// Ogni occorrenza cade nel turno giusto e in un giorno attivo
verifica(occ.allSatisfy { o in
    let s = o.svegliaID == "s2" ? secondo : def
    return LogicaTurni.suona(s, il: o.data, primoLunedi: LogicaTurni.primoLunediPredefinito, cal)
}, "ogni occorrenza rispetta turno e giorni")
// Intervallo tra occorrenze della stessa sveglia: mai 7 giorni tra venerdì e lunedì successivo? ven->lun = 3; tra settimane alterne ven -> lun dopo 10 giorni
let soloDef = occ.filter { $0.svegliaID == "sveglia-5" }
for i in 1..<soloDef.count {
    let giorni = LogicaTurni.settimaneTra(LogicaTurni.lunedi(di: soloDef[i-1].data, cal), LogicaTurni.lunedi(di: soloDef[i].data, cal), cal)
    verifica(giorni == 0 || giorni == 2, "stessa sveglia: settimane consecutive o alternate di 2")
}

// 11. Confronto con la logica JavaScript della web app (file generato a parte, non incluso nel repository)
let args = CommandLine.arguments
if args.count > 1, let testo = try? String(contentsOfFile: args[1], encoding: .utf8) {
    var righe = 0
    var diversi = 0
    for riga in testo.split(separator: "\n") {
        let c = riga.split(separator: ",").map(String.init)
        righe += 1
        if c.count == 3 {
            // data,riferimento,turno
            let t = LogicaTurni.turno(per: giorno(c[0]), primoLunedi: c[1], cal).rawValue
            if t != c[2] { diversi += 1; if diversi < 5 { print("diverso: \(riga) swift=\(t)") } }
        } else if c.count == 6 {
            // tipo,adessoData,adessoOra,riferimento,sveglie,risultato
            // formato: N,yyyy-MM-dd,HH:mm,rif,descrizione sveglie,risultato
        }
    }
    verifica(righe > 0 && diversi == 0, "confronto turni con JS: \(righe) righe, \(diversi) diversi")
    print("Confronto turni JS: \(righe) righe, \(diversi) diversi")
}
if args.count > 2, let testo = try? String(contentsOfFile: args[2], encoding: .utf8) {
    var righe = 0
    var diversi = 0
    for riga in testo.split(separator: "\n") {
        let c = riga.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard c.count == 5 else { continue }
        righe += 1
        // adesso(yyyy-MM-dd HH:mm)|rif|sveglie(id:h:m:turno:giorni:enabled;...)|prossima attesa|occorrenze attese
        let parti = c[0].split(separator: " ").map(String.init)
        let hm = parti[1].split(separator: ":").map { Int($0)! }
        let adesso = alle(parti[0], hm[0], hm[1])
        var sveglie: [Sveglia] = []
        for s in c[2].split(separator: ";") {
            let f = s.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
            var sv = Sveglia.nuova(id: f[0])
            sv.hour = Int(f[1])!; sv.minute = Int(f[2])!
            sv.turno = Turno(rawValue: f[3])!
            sv.days = f[4].map { $0 == "1" }
            sv.enabled = f[5] == "1"
            sveglie.append(sv)
        }
        let p = LogicaTurni.prossima(sveglie: sveglie, adesso: adesso, primoLunedi: c[1], cal)
        let ps = p.map { "\($0.svegliaID)@\(LogicaTurni.chiaveGiorno($0.data, cal)) \(FormatoOra($0.data))" } ?? "-"
        if ps != c[3] { diversi += 1; if diversi < 6 { print("prossima diversa: \(riga) swift=\(ps)") } }
        let occ = LogicaTurni.occorrenze(sveglie: sveglie, dopo: adesso, primoLunedi: c[1], giorni: 21, limite: 1000, cal)
        let os = occ.isEmpty ? "-" : occ.map { "\($0.svegliaID)@\(LogicaTurni.chiaveGiorno($0.data, cal)) \(FormatoOra($0.data))" }.joined(separator: " ")
        if os != c[4] { diversi += 1; if diversi < 6 { print("occorrenze diverse: \(riga) swift=\(os)") } }
    }
    verifica(righe > 0 && diversi == 0, "confronto prossime/occorrenze con JS: \(righe) casi, \(diversi) diversi")
    print("Confronto prossime/occorrenze JS: \(righe) casi, \(diversi) diversi")
}

func FormatoOra(_ d: Date) -> String {
    LogicaTurni.oraTesto(cal.component(.hour, from: d), cal.component(.minute, from: d))
}

// 12. Calendario mensile
let sett = LogicaTurni.settimaneDelMese(giorno("2026-12-15"), cal)
verifica(sett.count == 5, "dicembre 2026: 5 settimane, trovate \(sett.count)")
verifica(sett.allSatisfy { $0.count == 7 && LogicaTurni.indiceGiorno($0[0], cal) == 0 }, "settimane da lunedì")
let feb = LogicaTurni.settimaneDelMese(giorno("2027-02-10"), cal)
verifica(feb.count == 4, "febbraio 2027: 4 settimane, trovate \(feb.count)")

print("Test passati: \(passati), falliti: \(falliti)")
exit(falliti == 0 ? 0 : 1)
