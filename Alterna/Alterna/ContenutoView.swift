import SwiftUI

struct ContenutoView: View {
    @EnvironmentObject var archivio: Archivio
    @EnvironmentObject var coordinatore: Coordinatore

    @State private var adesso = Date()
    @State private var meseMostrato = Date()
    @State private var giornoScelto = Date()
    @State private var bozza: Sveglia? = nil
    @State private var creando = false

    private let orologio = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private var cal: Calendar { LogicaTurni.calendario() }

    var body: some View {
        ZStack {
            Tema.sfondo.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    intestazione
                    Text(testoProssima)
                        .font(.subheadline)
                        .foregroundColor(Tema.tenue)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 16)
                    settimane
                        .padding(.top, 16)
                    sezioneSveglie
                        .padding(.top, 32)
                    sezioneCalendario
                        .padding(.top, 32)
                    sezioneSistema
                        .padding(.top, 32)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            if bozza != nil {
                EditorSveglia(bozza: Binding(get: { bozza ?? Sveglia.nuova() }, set: { bozza = $0 }),
                              creando: creando,
                              onChiudi: { bozza = nil },
                              onSalva: { salvaBozza() },
                              onElimina: {
                                  if let b = bozza, !creando { archivio.elimina(b.id) }
                                  bozza = nil
                                  coordinatore.impostazioniCambiate()
                              })
            }
            if let s = coordinatore.squillo {
                SchermataSquillo(squillo: s,
                                 onPosponi: { coordinatore.posponiSquillo() },
                                 onFerma: { coordinatore.fermaSquillo() })
            }
        }
        .foregroundColor(Tema.testo)
        .onReceive(orologio) { adesso = $0 }
        .onAppear {
            meseMostrato = adesso
            giornoScelto = adesso
            #if DEBUG
            // Solo per gli screenshot automatici nel simulatore.
            switch ProcessInfo.processInfo.environment["ALTERNA_SCHERMO"] {
            case "editor":
                creando = false
                bozza = archivio.sveglie.first ?? Sveglia.nuova()
            case "squillo":
                coordinatore.mostraSquilloDiProva()
            default:
                break
            }
            #endif
        }
    }

    // MARK: Intestazione

    private var intestazione: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "alarm")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(Tema.primo)
                    Text("Alterna")
                        .font(.title3.weight(.semibold))
                }
                Text("Una settimana sì, una no.")
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
            }
            Spacer(minLength: 0)
            Text(Formato.ora(adesso))
                .font(.system(size: 24, weight: .semibold).monospacedDigit())
        }
    }

    private var testoProssima: String {
        let d = archivio.dati
        if let s = d.snooze, s.until > adesso {
            let nome = d.alarms.first(where: { $0.id == s.alarmId })?.label ?? "Sveglia"
            return "\(nome) posposta: suona \(Formato.relativo(s.until, adesso: adesso, cal)) alle \(Formato.ora(s.until))."
        }
        if let p = LogicaTurni.prossima(sveglie: d.alarms, adesso: adesso, primoLunedi: d.primoMonday, cal) {
            return "Prossima sveglia: \(Formato.relativo(p.data, adesso: adesso, cal)) alle \(LogicaTurni.oraTesto(p.hour, p.minute)), \(p.turno.nome.lowercased())."
        }
        return "Nessuna sveglia in programma."
    }

    // MARK: Questa / prossima settimana

    private var settimane: some View {
        let lunedi = LogicaTurni.lunedi(di: adesso, cal)
        let prossimo = LogicaTurni.aggiungiGiorni(7, a: lunedi, cal)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) {
                SchedaSettimana(titolo: "Questa settimana", lunedi: lunedi, adesso: adesso, giornoScelto: $giornoScelto)
                SchedaSettimana(titolo: "Prossima settimana", lunedi: prossimo, adesso: adesso, giornoScelto: $giornoScelto)
            }
            VStack(spacing: 12) {
                SchedaSettimana(titolo: "Questa settimana", lunedi: lunedi, adesso: adesso, giornoScelto: $giornoScelto)
                SchedaSettimana(titolo: "Prossima settimana", lunedi: prossimo, adesso: adesso, giornoScelto: $giornoScelto)
            }
        }
    }

    // MARK: Sveglie

    private var sezioneSveglie: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sveglie")
                .font(.title3.weight(.semibold))
            let lista = archivio.sveglieOrdinate
            if lista.isEmpty {
                Text("Nessuna sveglia. Aggiungine una e scegli il turno: suonerà solo in quelle settimane.")
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 32)
                    .overlay(RoundedRectangle(cornerRadius: Tema.raggio).strokeBorder(Tema.linea, style: StrokeStyle(lineWidth: 1, dash: [5])))
            } else {
                ForEach(lista) { s in
                    RigaSveglia(sveglia: s, adesso: adesso, onModifica: {
                        creando = false
                        bozza = s
                    }, onAttiva: { attiva in
                        archivio.impostaAttiva(s.id, attiva)
                        coordinatore.impostazioniCambiate()
                    })
                }
            }
            Button {
                creando = true
                bozza = Sveglia.nuova()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                    Text("Nuova sveglia")
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Tema.superficie)
                .overlay(Capsule().strokeBorder(Tema.linea, lineWidth: 1))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Calendario

    private var sezioneCalendario: some View {
        let turnoOggi = LogicaTurni.turno(per: adesso, primoLunedi: archivio.primoMonday, cal)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Calendario")
                    .font(.title3.weight(.semibold))
                Spacer()
                Button {
                    archivio.invertiTurni()
                    coordinatore.impostazioniCambiate()
                } label: {
                    Text("Inverti i turni")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .frame(height: 44)
                        .background(Tema.superficie2)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 16) {
                legenda(Tema.primo, "Primo turno")
                legenda(Tema.secondo, "Secondo turno")
            }
            .font(.subheadline.weight(.medium))
            Text("Le settimane vanno da lunedì a domenica e si alternano. Il puntino segna un giorno in cui suona una sveglia. Questa settimana è il \(turnoOggi == .primo ? "primo" : "secondo") turno.")
                .font(.subheadline)
                .foregroundColor(Tema.tenue)
                .fixedSize(horizontal: false, vertical: true)
            CalendarioMese(mese: $meseMostrato, adesso: adesso, giornoScelto: $giornoScelto)
            DettaglioGiorno(giorno: giornoScelto, adesso: adesso)
        }
    }

    private func legenda(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 4).fill(c).frame(width: 16, height: 16)
            Text(t)
        }
    }

    // MARK: Permessi, prova, stato programmazione

    private var sezioneSistema: some View {
        let e = coordinatore.esito
        return VStack(alignment: .leading, spacing: 12) {
            Text("Suoneria")
                .font(.title3.weight(.semibold))

            if e.permessoNegato {
                avviso(icona: "exclamationmark.triangle.fill", colore: Color(hex: 0xE5534B),
                       testo: coordinatore.usaAlarmKit
                       ? "Il permesso per le sveglie è stato negato: Alterna NON può suonare. Apri Impostazioni e consenti le sveglie per Alterna."
                       : "Il permesso per le notifiche è stato negato: Alterna NON può suonare. Apri Impostazioni e consenti le notifiche per Alterna.")
                Button("Apri Impostazioni") { coordinatore.apriImpostazioni() }
                    .buttonStyle(BottonePieno())
            } else if e.permessoDaChiedere {
                Text(coordinatore.usaAlarmKit
                     ? "Per suonare anche ad app chiusa e a telefono bloccato, Alterna deve poter creare sveglie di sistema."
                     : "Per avvisarti, Alterna deve poter mandare notifiche.")
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
                Button(coordinatore.usaAlarmKit ? "Consenti le sveglie" : "Consenti le notifiche") { coordinatore.chiediPermesso() }
                    .buttonStyle(BottonePieno())
            } else if e.autorizzato {
                Label(coordinatore.usaAlarmKit ? "Sveglie di sistema consentite." : "Notifiche consentite.", systemImage: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundColor(Tema.secondo)
            }

            if coordinatore.usaAlarmKit {
                Text("Su iOS 26 o successivo Alterna usa le sveglie di sistema: suonano anche con l'app chiusa, a telefono bloccato, in silenzioso e con le Full Immersion.")
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                avviso(icona: "speaker.slash.fill", colore: Tema.primo,
                       testo: "Su questo iPhone (prima di iOS 26) Alterna usa le notifiche: NON suonano se il telefono è in silenzioso o con una Full Immersion attiva. Tieni la suoneria accesa e il volume alto.")
            }

            if let fino = e.programmateFino {
                Text("Sveglie programmate fino a \(Formato.dataOra(fino)) (\(e.numeroProgrammate) in tutto). Riapri Alterna prima di quella data per programmare le successive.")
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
                    .fixedSize(horizontal: false, vertical: true)
            } else if e.autorizzato {
                Text("Nessuna sveglia programmata.")
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
            }
            if let err = e.errore {
                Text("Problema nella programmazione: \(err)")
                    .font(.footnote)
                    .foregroundColor(Color(hex: 0xE5534B))
            }

            Button {
                coordinatore.provaSveglia()
            } label: {
                Text("Prova sveglia (tra 1 minuto)")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .overlay(Capsule().strokeBorder(Tema.testo, lineWidth: 1))
            }
            .buttonStyle(.plain)
            if let m = coordinatore.messaggioProva {
                Text(m)
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func avviso(icona: String, colore: Color, testo: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icona).foregroundColor(colore)
            Text(testo)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.superficie)
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(colore.opacity(0.6), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func salvaBozza() {
        guard var b = bozza, b.days.contains(true) else { return }
        if creando {
            b.enabled = true
        } else if let esistente = archivio.sveglie.first(where: { $0.id == b.id }) {
            b.enabled = esistente.enabled
        }
        archivio.salvaSveglia(b)
        bozza = nil
        creando = false
        coordinatore.impostazioniCambiate()
    }
}

struct BottonePieno: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 18)
            .frame(height: 44)
            .background(Tema.testo)
            .foregroundColor(Tema.sfondo)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
