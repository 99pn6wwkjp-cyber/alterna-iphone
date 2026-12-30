import Foundation
import SwiftUI
import UserNotifications
import AVFoundation
import Combine

struct SquilloInCorso: Identifiable, Equatable {
    var id: String
    var svegliaID: String?
    var titolo: String
    var turno: Turno
    var hour: Int
    var minute: Int
    var prova: Bool
}

@MainActor
final class Coordinatore: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published var esito = EsitoProgrammazione()
    @Published var squillo: SquilloInCorso? = nil
    @Published var messaggioProva: String? = nil
    @Published var usaAlarmKit = false

    let archivio: Archivio
    private let notifiche = ProgrammatoreNotifiche()
    private var lettore: AVAudioPlayer?
    private var lavoro: Task<Void, Never>? = nil
    private var timer: Timer?

    init(archivio: Archivio) {
        self.archivio = archivio
        super.init()
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { usaAlarmKit = true }
        #endif
        UNUserNotificationCenter.current().delegate = self
        notifiche.registraCategorie()
    }

    var motoreDescrizione: String {
        usaAlarmKit ? "Allarmi di sistema (AlarmKit)" : "Notifiche"
    }

    func avvia() {
        aggiornaPermessoERiprogramma(chiediSeServe: true)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.controllaSquilloInApp() }
        }
    }

    func aggiornaPermessoERiprogramma(chiediSeServe: Bool) {
        lavoro?.cancel()
        lavoro = Task { await self.esegui(chiediSeServe: chiediSeServe) }
    }

    private func esegui(chiediSeServe: Bool) async {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *), usaAlarmKit {
            if chiediSeServe && MotoreAlarmKit.statoPermesso() == .notDetermined {
                _ = await MotoreAlarmKit.chiediPermesso()
            }
            esito = await MotoreAlarmKit.riprogramma(dati: archivio.dati, adesso: Date())
            return
        }
        #endif
        if chiediSeServe && (await notifiche.statoPermesso()) == .notDetermined {
            _ = await notifiche.chiediPermesso()
        }
        esito = await notifiche.riprogramma(dati: archivio.dati, adesso: Date())
    }

    func chiediPermesso() {
        aggiornaPermessoERiprogramma(chiediSeServe: true)
    }

    func impostazioniCambiate() {
        aggiornaPermessoERiprogramma(chiediSeServe: false)
    }

    func apriImpostazioni() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Prova

    func provaSveglia() {
        let quando = Date().addingTimeInterval(60)
        let turno = LogicaTurni.turno(per: Date(), primoLunedi: archivio.primoMonday, LogicaTurni.calendario())
        Task {
            var ok = false
            #if canImport(AlarmKit)
            if #available(iOS 26.0, *), usaAlarmKit {
                if MotoreAlarmKit.statoPermesso() == .notDetermined { _ = await MotoreAlarmKit.chiediPermesso() }
                ok = await MotoreAlarmKit.prova(tra: 60, turno: turno)
            } else {
                ok = await provaConNotifica(quando: quando, turno: turno)
            }
            #else
            ok = await provaConNotifica(quando: quando, turno: turno)
            #endif
            let f = DateFormatter()
            f.locale = Locale(identifier: "it_IT")
            f.dateFormat = "HH:mm"
            messaggioProva = ok
                ? "Prova fissata alle \(f.string(from: quando)). Chiudi l'app e blocca il telefono: deve suonare tra circa un minuto."
                : "Non riesco a fissare la prova: controlla che il permesso sia concesso."
            if !usaAlarmKit { await ricaricaEsitoNotifiche() }
        }
    }

    private func provaConNotifica(quando: Date, turno: Turno) async -> Bool {
        if (await notifiche.statoPermesso()) == .notDetermined { _ = await notifiche.chiediPermesso() }
        let stato = await notifiche.statoPermesso()
        guard stato == .authorized || stato == .provisional else { return false }
        return await notifiche.programmaSingola(id: "prova", titolo: "Prova sveglia", corpo: "Se senti questo suono, le notifiche funzionano.",
                                                turno: turno, tipo: .prova, svegliaID: nil, data: quando)
    }

    private func ricaricaEsitoNotifiche() async {
        esito = await notifiche.riprogramma(dati: archivio.dati, adesso: Date())
    }

    // MARK: - Squillo dentro l'app (come la web app, solo a app aperta)

    private func controllaSquilloInApp() {
        guard squillo == nil else { return }
        let adesso = Date()
        let cal = LogicaTurni.calendario()
        let d = archivio.dati
        if let s = d.snooze {
            let ritardo = adesso.timeIntervalSince(s.until)
            if ritardo >= 0 {
                if ritardo > LogicaTurni.finestraSquillo { archivio.annullaPosposta(); return }
                guard let sv = d.alarms.first(where: { $0.id == s.alarmId && $0.enabled }) else { archivio.annullaPosposta(); return }
                archivio.annullaPosposta()
                mostra(sv, prova: false)
                return
            }
        }
        let fermate = Set(d.dismissed)
        for sv in d.sveglie where LogicaTurni.suona(sv, il: adesso, primoLunedi: d.primoMonday, cal) {
            let t = LogicaTurni.orario(sv, nel: adesso, cal)
            let diff = adesso.timeIntervalSince(t)
            if diff < 0 || diff >= LogicaTurni.finestraSquillo { continue }
            if fermate.contains(chiaveSquillo(sv, adesso, cal)) { continue }
            archivio.segnaFermata(chiaveSquillo(sv, adesso, cal))
            mostra(sv, prova: false)
            return
        }
    }

    private func mostra(_ sv: Sveglia, prova: Bool) {
        squillo = SquilloInCorso(id: sv.id, svegliaID: sv.id, titolo: sv.label, turno: sv.turno, hour: sv.hour, minute: sv.minute, prova: prova)
        suonaInApp(sv.turno)
    }

    private func suonaInApp(_ turno: Turno) {
        let nome = turno == .primo ? "alterna_primo" : "alterna_secondo"
        guard let url = Bundle.main.url(forResource: nome, withExtension: "caf") else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        lettore = try? AVAudioPlayer(contentsOf: url)
        lettore?.numberOfLoops = -1
        lettore?.volume = 1
        lettore?.play()
    }

    private func fermaSuono() {
        lettore?.stop()
        lettore = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func fermaSquillo() {
        guard let s = squillo else { return }
        if let id = s.svegliaID, let sv = archivio.sveglie.first(where: { $0.id == id }) {
            archivio.segnaFermata(chiaveSquillo(sv, Date(), LogicaTurni.calendario()))
        }
        archivio.annullaPosposta()
        fermaSuono()
        squillo = nil
        Task {
            if !usaAlarmKit { await notifiche.togliRipetizioni(svegliaID: s.svegliaID) }
            impostazioniCambiate()
        }
    }

    func posponiSquillo() {
        guard let s = squillo else { return }
        fermaSuono()
        squillo = nil
        guard let id = s.svegliaID else { return }
        let fino = Date().addingTimeInterval(TimeInterval(LogicaTurni.minutiPosponi * 60))
        archivio.posponi(id, fino: fino)
        Task {
            if !usaAlarmKit {
                await notifiche.togliRipetizioni(svegliaID: id)
                let sv = archivio.sveglie.first { $0.id == id }
                _ = await notifiche.programmaSingola(id: "posposta", titolo: "\(sv?.label ?? "Sveglia") · \(s.turno.nome)",
                                                     corpo: "Sveglia posposta.", turno: s.turno, tipo: .sveglia, svegliaID: id, data: fino)
            }
            impostazioniCambiate()
        }
    }

    #if DEBUG
    /// Solo per gli screenshot automatici nel simulatore: mostra la schermata di squillo senza suono.
    func mostraSquilloDiProva() {
        let sv = archivio.sveglie.first ?? Sveglia.nuova()
        squillo = SquilloInCorso(id: sv.id, svegliaID: sv.id, titolo: sv.label, turno: sv.turno, hour: sv.hour, minute: sv.minute, prova: false)
    }
    #endif

    // MARK: - Delegate notifiche

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let info = notification.request.content.userInfo
        let id = notification.request.identifier
        Task { @MainActor in
            self.gestisciConsegna(info: info, identificatore: id)
        }
        completionHandler([])
    }

    private func gestisciConsegna(info: [AnyHashable: Any], identificatore: String) {
        guard identificatore.hasPrefix(ProgrammatoreNotifiche.prefisso) else { return }
        let turno = Turno(rawValue: info["turno"] as? String ?? "") ?? .primo
        let tipo = info["tipo"] as? String ?? "sveglia"
        let sid = info["svegliaID"] as? String
        if tipo == TipoSquillo.prova.rawValue {
            squillo = SquilloInCorso(id: "prova", svegliaID: nil, titolo: "Prova sveglia", turno: turno,
                                     hour: Calendar.current.component(.hour, from: Date()), minute: Calendar.current.component(.minute, from: Date()), prova: true)
            suonaInApp(turno)
            return
        }
        if let sid, let sv = archivio.sveglie.first(where: { $0.id == sid }) {
            if squillo == nil { mostra(sv, prova: false) }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let azione = response.actionIdentifier
        Task { @MainActor in
            await self.gestisciRisposta(info: info, azione: azione)
            completionHandler()
        }
    }

    private func gestisciRisposta(info: [AnyHashable: Any], azione: String) async {
        let sid = info["svegliaID"] as? String
        let turno = Turno(rawValue: info["turno"] as? String ?? "") ?? .primo
        if azione == ProgrammatoreNotifiche.azionePosponi, let sid, !sid.isEmpty {
            await notifiche.togliRipetizioni(svegliaID: sid)
            let fino = Date().addingTimeInterval(TimeInterval(LogicaTurni.minutiPosponi * 60))
            archivio.posponi(sid, fino: fino)
            let sv = archivio.sveglie.first { $0.id == sid }
            _ = await notifiche.programmaSingola(id: "posposta", titolo: "\(sv?.label ?? "Sveglia") · \(turno.nome)",
                                                 corpo: "Sveglia posposta.", turno: turno, tipo: .sveglia, svegliaID: sid, data: fino)
        } else if azione == ProgrammatoreNotifiche.azioneFerma || azione == UNNotificationDefaultActionIdentifier {
            await notifiche.togliRipetizioni(svegliaID: (sid?.isEmpty ?? true) ? nil : sid)
            if azione == UNNotificationDefaultActionIdentifier, let sid, !sid.isEmpty,
               let sv = archivio.sveglie.first(where: { $0.id == sid }), squillo == nil {
                mostra(sv, prova: false)
            }
        }
        impostazioniCambiate()
    }
}
