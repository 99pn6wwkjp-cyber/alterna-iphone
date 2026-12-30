import Foundation
import UserNotifications
import UIKit

enum TipoSquillo: String {
    case sveglia
    case prova
}

/// Una voce da programmare nel sistema.
struct VoceProgrammata: Equatable {
    /// Identificatore stabile.
    var id: String
    var data: Date
    var titolo: String
    var turno: Turno
    var tipo: TipoSquillo
    /// Sveglia di origine (per posporre).
    var svegliaID: String?
}

struct EsitoProgrammazione: Equatable {
    enum Motore: String { case alarmKit, notifiche, nessuno }
    var motore: Motore = .nessuno
    var autorizzato: Bool = false
    var permessoNegato: Bool = false
    var permessoDaChiedere: Bool = true
    /// Ultimo istante coperto dalla programmazione.
    var programmateFino: Date? = nil
    var numeroProgrammate: Int = 0
    var errore: String? = nil
    /// Vero se il limite di sistema ha ridotto la finestra.
    var limiteRaggiunto: Bool = false
}

enum Pianificazione {
    /// Quante occorrenze future programmare al massimo con AlarmKit.
    static let massimoAlarmKit = 48
    /// Notifiche locali: iOS ne tiene al massimo 64 in attesa.
    static let massimoNotifiche = 64
    /// Ripetizioni per ogni sveglia con le notifiche (il suono dura meno di 30 s).
    static let ripetizioniNotifica = 3
    static let passoRipetizione: TimeInterval = 25
    /// Riserva per "prova sveglia" e "posponi".
    static let riservaNotifiche = 1 + ripetizioniNotifica
    static let giorniOrizzonte = 400

    static func titolo(_ o: Occorrenza) -> String {
        "\(o.label) · \(o.turno.nome)"
    }

    static func voci(archivio dati: DatiAlterna, adesso: Date, limite: Int, cal: Calendar) -> [VoceProgrammata] {
        let occ = LogicaTurni.occorrenze(sveglie: dati.alarms, dopo: adesso, primoLunedi: dati.primoMonday,
                                         giorni: giorniOrizzonte, limite: limite, cal)
        var voci = occ.map { o in
            VoceProgrammata(id: "sveglia|\(o.svegliaID)|\(Int(o.data.timeIntervalSince1970))",
                            data: o.data, titolo: titolo(o), turno: o.turno, tipo: .sveglia, svegliaID: o.svegliaID)
        }
        if let s = dati.snooze, s.until > adesso, let sv = dati.alarms.first(where: { $0.id == s.alarmId && $0.enabled }) {
            voci.append(VoceProgrammata(id: "posposta|\(sv.id)|\(Int(s.until.timeIntervalSince1970))",
                                        data: s.until, titolo: "\(sv.label) · \(sv.turno.nome)", turno: sv.turno,
                                        tipo: .sveglia, svegliaID: sv.id))
        }
        voci.sort { $0.data < $1.data }
        return voci
    }

    static func nomeSuono(_ t: Turno) -> String {
        t == .primo ? "alterna_primo.caf" : "alterna_secondo.caf"
    }
}

/// Programmazione con le notifiche locali (iOS 16-18, e iOS più recenti se AlarmKit non è disponibile).
/// Le notifiche NON suonano con la suoneria in silenzioso o con una Full Immersion attiva.
@MainActor
final class ProgrammatoreNotifiche {
    static let categoria = "ALTERNA_SVEGLIA"
    static let azionePosponi = "ALTERNA_POSPONI"
    static let azioneFerma = "ALTERNA_FERMA"
    static let prefisso = "alterna."

    let centro = UNUserNotificationCenter.current()

    func registraCategorie() {
        let posponi = UNNotificationAction(identifier: ProgrammatoreNotifiche.azionePosponi, title: "Posponi", options: [])
        let ferma = UNNotificationAction(identifier: ProgrammatoreNotifiche.azioneFerma, title: "Ferma", options: [.destructive])
        let cat = UNNotificationCategory(identifier: ProgrammatoreNotifiche.categoria, actions: [posponi, ferma],
                                         intentIdentifiers: [], options: [])
        centro.setNotificationCategories([cat])
    }

    func statoPermesso() async -> UNAuthorizationStatus {
        await centro.notificationSettings().authorizationStatus
    }

    func chiediPermesso() async -> Bool {
        (try? await centro.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    private func contenuto(_ v: VoceProgrammata, ripetizione: Int) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = v.tipo == .prova ? "Prova sveglia" : v.titolo
        c.body = v.tipo == .prova ? "Se senti questo suono, le notifiche funzionano." : "È ora di svegliarsi."
        c.sound = UNNotificationSound(named: UNNotificationSoundName(Pianificazione.nomeSuono(v.turno)))
        c.categoryIdentifier = ProgrammatoreNotifiche.categoria
        c.userInfo = ["svegliaID": v.svegliaID ?? "", "turno": v.turno.rawValue, "tipo": v.tipo.rawValue,
                      "ripetizione": ripetizione]
        c.threadIdentifier = "alterna"
        return c
    }

    private func richiesta(id: String, contenuto: UNNotificationContent, data: Date) -> UNNotificationRequest {
        let secondi = max(1, data.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: secondi, repeats: false)
        return UNNotificationRequest(identifier: ProgrammatoreNotifiche.prefisso + id, content: contenuto, trigger: trigger)
    }

    /// Cancella le notifiche di Alterna ancora in attesa e riprogramma la finestra.
    func riprogramma(dati: DatiAlterna, adesso: Date) async -> EsitoProgrammazione {
        var esito = EsitoProgrammazione()
        esito.motore = .notifiche
        let stato = await statoPermesso()
        esito.permessoDaChiedere = stato == .notDetermined
        esito.permessoNegato = stato == .denied
        esito.autorizzato = stato == .authorized || stato == .provisional || stato == .ephemeral

        let pendenti = await centro.pendingNotificationRequests()
        let nostre = pendenti.filter { $0.identifier.hasPrefix(ProgrammatoreNotifiche.prefisso) }
        // Conserva la prova e le ripetizioni di una posposizione già fissate, se future.
        let daTenere = nostre.filter { r in
            guard r.identifier.contains(".mantieni.") else { return false }
            if let t = r.trigger as? UNTimeIntervalNotificationTrigger, let p = t.nextTriggerDate() { return p > adesso }
            return false
        }
        let daTogliere = nostre.filter { r in !daTenere.contains(where: { $0.identifier == r.identifier }) }
        centro.removePendingNotificationRequests(withIdentifiers: daTogliere.map { $0.identifier })

        guard esito.autorizzato else { return esito }

        let altriPendenti = pendenti.count - nostre.count
        let disponibili = max(0, Pianificazione.massimoNotifiche - altriPendenti - daTenere.count - Pianificazione.riservaNotifiche)
        let perSveglia = Pianificazione.ripetizioniNotifica
        let quante = disponibili / perSveglia
        let cal = LogicaTurni.calendario()
        let voci = Pianificazione.voci(archivio: dati, adesso: adesso, limite: max(1, quante), cal: cal)
        var programmate = 0
        var ultima: Date? = nil
        for v in voci.prefix(quante) {
            var ok = true
            for r in 0..<perSveglia {
                let quando = v.data.addingTimeInterval(Double(r) * Pianificazione.passoRipetizione)
                let req = richiesta(id: "\(v.id)|\(r)", contenuto: contenuto(v, ripetizione: r), data: quando)
                do { try await centro.add(req) } catch {
                    ok = false
                    esito.errore = error.localizedDescription
                    esito.limiteRaggiunto = true
                }
                if !ok { break }
            }
            if !ok { break }
            programmate += 1
            ultima = v.data
        }
        esito.numeroProgrammate = programmate
        esito.programmateFino = ultima
        if voci.count > quante { esito.limiteRaggiunto = true }
        return esito
    }

    /// Programma una notifica singola (prova o posposizione) con le sue ripetizioni, conservata alla riprogrammazione.
    func programmaSingola(id: String, titolo: String, corpo: String, turno: Turno, tipo: TipoSquillo, svegliaID: String?, data: Date) async -> Bool {
        var tutto = true
        for r in 0..<Pianificazione.ripetizioniNotifica {
            let c = UNMutableNotificationContent()
            c.title = titolo
            c.body = corpo
            c.sound = UNNotificationSound(named: UNNotificationSoundName(Pianificazione.nomeSuono(turno)))
            c.categoryIdentifier = ProgrammatoreNotifiche.categoria
            c.userInfo = ["svegliaID": svegliaID ?? "", "turno": turno.rawValue, "tipo": tipo.rawValue, "ripetizione": r]
            let quando = data.addingTimeInterval(Double(r) * Pianificazione.passoRipetizione)
            let req = richiesta(id: "mantieni.\(id)|\(r)", contenuto: c, data: quando)
            do { try await centro.add(req) } catch { tutto = false }
        }
        return tutto
    }

    /// Toglie le ripetizioni ancora in attesa di una sveglia appena fermata o posposta.
    func togliRipetizioni(svegliaID: String?) async {
        let pendenti = await centro.pendingNotificationRequests()
        let ids = pendenti.filter { r in
            guard r.identifier.hasPrefix(ProgrammatoreNotifiche.prefisso) else { return false }
            guard let s = svegliaID else { return true }
            return (r.content.userInfo["svegliaID"] as? String) == s
        }.map { $0.identifier }
        centro.removePendingNotificationRequests(withIdentifiers: ids)
        let consegnate = await centro.deliveredNotifications()
        let dids = consegnate.filter { n in
            guard n.request.identifier.hasPrefix(ProgrammatoreNotifiche.prefisso) else { return false }
            guard let s = svegliaID else { return true }
            return (n.request.content.userInfo["svegliaID"] as? String) == s
        }.map { $0.request.identifier }
        centro.removeDeliveredNotifications(withIdentifiers: dids)
    }
}
