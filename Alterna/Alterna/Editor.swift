import SwiftUI

struct EditorSveglia: View {
    @Binding var bozza: Sveglia
    let creando: Bool
    let onChiudi: () -> Void
    let onSalva: () -> Void
    let onElimina: () -> Void

    private var valida: Bool { bozza.days.contains(true) }

    var body: some View {
        ZStack(alignment: .bottom) {
            Tema.velo.ignoresSafeArea()
                .onTapGesture { onChiudi() }
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(creando ? "Nuova sveglia" : "Modifica sveglia")
                                    .font(.title3.weight(.semibold))
                                Text("Suona solo nelle settimane del turno che scegli. L’altra settimana resta in silenzio.")
                                    .font(.subheadline)
                                    .foregroundColor(Tema.tenue)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            Button(action: onChiudi) {
                                Image(systemName: "xmark")
                                    .frame(width: 44, height: 44)
                                    .background(Tema.sfondo)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Chiudi")
                        }
                        .padding(.bottom, 16)

                        HStack(alignment: .center, spacing: 20) {
                            SelettoreNumero(etichetta: "Ore", valore: $bozza.hour, modulo: 24)
                            Text(":")
                                .font(.largeTitle.weight(.semibold))
                                .foregroundColor(Tema.tenue)
                                .padding(.bottom, 24)
                            SelettoreNumero(etichetta: "Minuti", valore: $bozza.minute, modulo: 60)
                        }
                        .frame(maxWidth: .infinity)

                        Text("Nome")
                            .font(.subheadline.weight(.medium))
                            .padding(.top, 20)
                        TextField("Nome della sveglia", text: Binding(
                            get: { bozza.label },
                            set: { bozza.label = String($0.prefix(40)) }))
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 16)
                            .frame(height: 48)
                            .background(Tema.sfondo)
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Tema.linea, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .padding(.top, 8)

                        Text("Turno")
                            .font(.subheadline.weight(.medium))
                            .padding(.top, 20)
                        HStack(spacing: 8) {
                            ForEach(Turno.allCases, id: \.self) { t in
                                Button {
                                    bozza.turno = t
                                } label: {
                                    Text(t.nome)
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 56)
                                        .background(bozza.turno == t ? Tema.colore(t) : Tema.superficie2)
                                        .foregroundColor(bozza.turno == t ? Tema.inchiostro(t) : Tema.testo)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(bozza.turno == t ? .isSelected : [])
                            }
                        }
                        .padding(.top, 8)
                        Text(bozza.turno == .primo ? "Settimane gialle, una sì e una no." : "Settimane verdi, una sì e una no.")
                            .font(.subheadline)
                            .foregroundColor(Tema.tenue)
                            .padding(.top, 8)

                        Text("Giorni")
                            .font(.subheadline.weight(.medium))
                            .padding(.top, 20)
                        HStack(spacing: 4) {
                            ForEach(0..<7, id: \.self) { i in
                                let acceso = i < bozza.days.count && bozza.days[i]
                                Button {
                                    var d = bozza.days
                                    while d.count < 7 { d.append(false) }
                                    d[i].toggle()
                                    bozza.days = d
                                } label: {
                                    Text(LogicaTurni.giorniBrevi[i])
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(acceso ? Tema.colore(bozza.turno) : Tema.sfondo)
                                        .foregroundColor(acceso ? Tema.inchiostro(bozza.turno) : Tema.tenue)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(LogicaTurni.giorniLunghi[i])
                                .accessibilityAddTraits(acceso ? .isSelected : [])
                            }
                        }
                        .padding(.top, 8)
                        if !valida {
                            Text("Scegli almeno un giorno.")
                                .font(.subheadline)
                                .foregroundColor(Tema.tenue)
                                .padding(.top, 8)
                        }

                        Button(action: onSalva) {
                            Text("Salva")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Tema.testo)
                                .foregroundColor(Tema.sfondo)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(!valida)
                        .opacity(valida ? 1 : 0.4)
                        .padding(.top, 24)

                        Button(action: creando ? onChiudi : onElimina) {
                            Text(creando ? "Annulla" : "Elimina sveglia")
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(Tema.tenue)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                    }
                    .padding(20)
                }
            }
            .foregroundColor(Tema.testo)
            .background(Tema.superficie)
            .clipShape(RoundedRectangle(cornerRadius: Tema.raggio))
            .overlay(RoundedRectangle(cornerRadius: Tema.raggio).strokeBorder(Tema.linea, lineWidth: 1))
            .frame(maxHeight: 720)
            .padding(.horizontal, 0)
        }
        .transition(.opacity)
    }
}

struct SelettoreNumero: View {
    let etichetta: String
    @Binding var valore: Int
    let modulo: Int

    var body: some View {
        VStack(spacing: 8) {
            bottone("chevron.up", "Aumenta \(etichetta.lowercased())") { valore = (valore + 1) % modulo }
            Text(String(format: "%02d", valore))
                .font(.system(size: 48, weight: .semibold).monospacedDigit())
                .frame(width: 72)
            bottone("chevron.down", "Diminuisci \(etichetta.lowercased())") { valore = (valore - 1 + modulo) % modulo }
            Text(etichetta)
                .font(.caption.weight(.medium))
                .foregroundColor(Tema.tenue)
        }
    }

    private func bottone(_ icona: String, _ nome: String, azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            Image(systemName: icona)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(Tema.superficie2)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nome)
    }
}

struct SchermataSquillo: View {
    let squillo: SquilloInCorso
    let onPosponi: () -> Void
    let onFerma: () -> Void
    @State private var pulsa = false

    var body: some View {
        let t = squillo.turno
        ZStack {
            Tema.colore(t).ignoresSafeArea()
            VStack(spacing: 0) {
                Circle()
                    .strokeBorder(Tema.inchiostro(t), lineWidth: 4)
                    .frame(width: 112, height: 112)
                    .scaleEffect(pulsa ? 1.04 : 1)
                    .opacity(pulsa ? 0.82 : 1)
                    .padding(.bottom, 32)
                Text(squillo.titolo.uppercased())
                    .font(.subheadline.weight(.semibold))
                    .tracking(1)
                Text(LogicaTurni.oraTesto(squillo.hour, squillo.minute))
                    .font(.system(size: 72, weight: .semibold).monospacedDigit())
                    .padding(.top, 8)
                if !squillo.prova {
                    Text(t.nome)
                        .font(.title3.weight(.semibold))
                        .padding(.top, 8)
                }
                HStack(spacing: 12) {
                    if !squillo.prova {
                        Button(action: onPosponi) {
                            Text("Posponi")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .overlay(Capsule().strokeBorder(Tema.inchiostro(t), lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                    }
                    Button(action: onFerma) {
                        Text("Ferma")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Tema.sfondo)
                            .foregroundColor(Tema.testo)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: 380)
                .padding(.top, 40)
            }
            .padding(.horizontal, 24)
            .foregroundColor(Tema.inchiostro(t))
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) { pulsa = true }
        }
    }
}
