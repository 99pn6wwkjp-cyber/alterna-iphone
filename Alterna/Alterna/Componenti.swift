import SwiftUI

struct SchedaSettimana: View {
    @EnvironmentObject var archivio: Archivio
    let titolo: String
    let lunedi: Date
    let adesso: Date
    @Binding var giornoScelto: Date

    var body: some View {
        let cal = LogicaTurni.calendario()
        let turno = LogicaTurni.turno(per: lunedi, primoLunedi: archivio.primoMonday, cal)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(titolo).font(.subheadline.weight(.semibold))
                Spacer()
                Text(turno.nome).font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 4)
            HStack(spacing: 0) {
                ForEach(LogicaTurni.settimana(da: lunedi, cal), id: \.self) { g in
                    CellaGiorno(giorno: g, turno: turno, adesso: adesso, nelMese: true, mostraGiorno: true, giornoScelto: $giornoScelto)
                }
            }
        }
        .padding(12)
        .foregroundColor(Tema.inchiostro(turno))
        .background(Tema.colore(turno))
        .clipShape(RoundedRectangle(cornerRadius: Tema.raggio))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(titolo), \(turno.nome)")
    }
}

struct CellaGiorno: View {
    @EnvironmentObject var archivio: Archivio
    let giorno: Date
    let turno: Turno
    let adesso: Date
    let nelMese: Bool
    let mostraGiorno: Bool
    @Binding var giornoScelto: Date

    var body: some View {
        let cal = LogicaTurni.calendario()
        let oggi = cal.isDate(giorno, inSameDayAs: adesso)
        let scelto = cal.isDate(giorno, inSameDayAs: giornoScelto)
        let suona = archivio.sveglie.contains { LogicaTurni.suona($0, il: giorno, primoLunedi: archivio.primoMonday, cal) }
        Button {
            giornoScelto = giorno
        } label: {
            VStack(spacing: 2) {
                if mostraGiorno {
                    Text(LogicaTurni.giorniBrevi[LogicaTurni.indiceGiorno(giorno, cal)])
                        .font(.caption.weight(.medium))
                }
                Text("\(cal.component(.day, from: giorno))")
                    .font(.body.weight(.semibold).monospacedDigit())
                    .frame(width: 32, height: 32)
                    .background(oggi ? Tema.inchiostro(turno) : Color.clear)
                    .foregroundColor(oggi ? Tema.colore(turno) : Color.primary)
                    .clipShape(Circle())
                Circle()
                    .fill(suona ? Color.primary.opacity(nelMese ? 1 : 1) : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .opacity(nelMese ? 1 : 0.4)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(scelto && !oggi ? Tema.sfondo : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Formato.giornoEsteso(giorno)), \(turno.nome)\(suona ? ", sveglia" : "")")
    }
}

struct CalendarioMese: View {
    @EnvironmentObject var archivio: Archivio
    @Binding var mese: Date
    let adesso: Date
    @Binding var giornoScelto: Date

    var body: some View {
        let cal = LogicaTurni.calendario()
        VStack(spacing: 8) {
            HStack {
                bottoneMese("chevron.left", "Mese precedente") {
                    mese = cal.date(byAdding: .month, value: -1, to: mese) ?? mese
                }
                Spacer()
                Text(Formato.mese(mese))
                    .font(.body.weight(.semibold).monospacedDigit())
                Spacer()
                bottoneMese("chevron.right", "Mese successivo") {
                    mese = cal.date(byAdding: .month, value: 1, to: mese) ?? mese
                }
            }
            HStack(spacing: 0) {
                ForEach(LogicaTurni.giorniBrevi, id: \.self) { g in
                    Text(g)
                        .font(.caption.weight(.medium))
                        .foregroundColor(Tema.tenue)
                        .frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 6) {
                ForEach(LogicaTurni.settimaneDelMese(mese, cal), id: \.self) { settimana in
                    let turno = LogicaTurni.turno(per: settimana[0], primoLunedi: archivio.primoMonday, cal)
                    HStack(spacing: 0) {
                        ForEach(settimana, id: \.self) { g in
                            CellaGiorno(giorno: g, turno: turno, adesso: adesso,
                                        nelMese: cal.isDate(g, equalTo: mese, toGranularity: .month),
                                        mostraGiorno: false, giornoScelto: $giornoScelto)
                        }
                    }
                    .foregroundColor(Tema.inchiostro(turno))
                    .background(Tema.colore(turno))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Settimana \(turno.nome)")
                }
            }
        }
        .padding(12)
        .background(Tema.superficie)
        .overlay(RoundedRectangle(cornerRadius: Tema.raggio).strokeBorder(Tema.linea, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: Tema.raggio))
    }

    private func bottoneMese(_ icona: String, _ etichetta: String, azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            Image(systemName: icona)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(Tema.superficie2)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(etichetta)
    }
}

struct DettaglioGiorno: View {
    @EnvironmentObject var archivio: Archivio
    let giorno: Date
    let adesso: Date

    var body: some View {
        let cal = LogicaTurni.calendario()
        let turno = LogicaTurni.turno(per: giorno, primoLunedi: archivio.primoMonday, cal)
        let sveglie = archivio.sveglieOrdinate.filter { LogicaTurni.suona($0, il: giorno, primoLunedi: archivio.primoMonday, cal) }
        VStack(alignment: .leading, spacing: 4) {
            Text(cal.isDate(giorno, inSameDayAs: adesso) ? "Oggi" : "Giorno scelto")
                .font(.subheadline)
                .foregroundColor(Tema.tenue)
            Text(Formato.giornoEsteso(giorno))
                .font(.body.weight(.semibold))
            Text(turno.nome)
                .font(.subheadline.weight(.medium))
                .foregroundColor(Tema.colore(turno))
            if sveglie.isEmpty {
                Text("Nessuna sveglia in questo giorno.")
                    .font(.subheadline)
                    .foregroundColor(Tema.tenue)
                    .padding(.top, 4)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(sveglie) { s in
                        HStack(spacing: 0) {
                            Text(LogicaTurni.oraTesto(s.hour, s.minute))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                            Text(" · \(s.label)")
                                .font(.subheadline)
                                .foregroundColor(Tema.tenue)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.superficie)
        .overlay(RoundedRectangle(cornerRadius: Tema.raggio).strokeBorder(Tema.linea, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: Tema.raggio))
    }
}

struct RigaSveglia: View {
    @EnvironmentObject var archivio: Archivio
    let sveglia: Sveglia
    let adesso: Date
    let onModifica: () -> Void
    let onAttiva: (Bool) -> Void

    var body: some View {
        let cal = LogicaTurni.calendario()
        let questa = sveglia.turno == LogicaTurni.turno(per: adesso, primoLunedi: archivio.primoMonday, cal)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onModifica) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(LogicaTurni.oraTesto(sveglia.hour, sveglia.minute))
                            .font(.system(size: 48, weight: .semibold).monospacedDigit())
                            .foregroundColor(sveglia.enabled ? Tema.testo : Tema.tenue)
                        Text(sveglia.label)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                        HStack(spacing: 0) {
                            Text(sveglia.turno.nome)
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(Tema.colore(sveglia.turno))
                            Text(" · \(LogicaTurni.descrizioneGiorni(sveglia.days))")
                                .font(.subheadline)
                                .foregroundColor(Tema.tenue)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                Toggle("", isOn: Binding(get: { sveglia.enabled }, set: { onAttiva($0) }))
                    .labelsHidden()
                    .tint(Tema.colore(sveglia.turno))
                    .accessibilityLabel(sveglia.enabled ? "Disattiva \(sveglia.label)" : "Attiva \(sveglia.label)")
            }
            Text(sveglia.enabled
                 ? (questa ? "Suona in questa settimana, nei giorni scelti." : "In silenzio questa settimana. Suona solo nelle settimane \(sveglia.turno.coloreNome).")
                 : "Spenta.")
                .font(.subheadline)
                .foregroundColor(Tema.tenue)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(Tema.superficie)
        .overlay(RoundedRectangle(cornerRadius: Tema.raggio).strokeBorder(Tema.linea, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: Tema.raggio))
    }
}
