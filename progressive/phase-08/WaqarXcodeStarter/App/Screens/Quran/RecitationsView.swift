import SwiftUI
import WaqarAudioCatalogCore
import WaqarPresentationCore

/// The five owner-approved reciters, in the approved order, with availability taken from the
/// bundled MP3Quran metadata snapshot. Streaming and downloads stay off until a written grant is
/// recorded in `WaqarAudioGrantRegistry` (owner decision 2026-10-26); nothing pretends to play.
struct RecitationsView: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @State private var selectedKey: String?
    private let snapshot = WaqarContentCatalogs.reciters()

    var body: some View {
        List {
            Section {
                Text("أسماء القرّاء وتوفّر السور من فهرس MP3Quran (بيانات وصفية فقط). التشغيل والتنزيل غير مفعّلين حتى الحصول على إذن مكتوب من المصدر.")
                    .font(.footnote).foregroundStyle(WaqarPalette.muted)
            }
            Section("القرّاء المعتمدون") {
                ForEach(snapshot?.reciters ?? [], id: \.ownerKey) { reciter in
                    Button { selectedKey = selectedKey == reciter.ownerKey ? nil : reciter.ownerKey } label: {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(reciter.nameArabic).font(.headline)
                                Text(availabilityText(reciter)).font(.caption).foregroundStyle(WaqarPalette.muted)
                            }
                            Spacer(minLength: 8)
                            WaqarStatusBadge(text: reciter.status == .listed ? "بانتظار إذن البث" : "غير متاح")
                        }
                        .foregroundStyle(WaqarPalette.ink)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reciter.\(reciter.ownerKey)")
                    if selectedKey == reciter.ownerKey, reciter.status == .listed {
                        surahRows(reciter)
                    }
                }
            }
            if let retrieved = snapshot?.retrievedUTC {
                Section {
                    Text("تاريخ لقطة الفهرس: \(WaqarArabic.digits(String(retrieved.prefix(10))))")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("التلاوات")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func availabilityText(_ reciter: ResolvedReciter) -> String {
        switch reciter.status {
        case .listed:
            return "رواية حفص عن عاصم · \(WaqarArabic.digits(reciter.availableSurahs.count)) سورة متاحة في المصدر"
        case .missingFromCatalog:
            return "غير متوفر في المصدر — لم نعثر على تسجيلات موثّقة لهذا القارئ"
        default:
            return "بيانات المصدر غير مكتملة"
        }
    }

    @ViewBuilder private func surahRows(_ reciter: ResolvedReciter) -> some View {
        ForEach(reciter.availableSurahs, id: \.self) { number in
            HStack {
                Text("\(WaqarArabic.digits(number)). \(library.surahTitle(number))")
                    .font(.subheadline)
                Spacer()
                Button {
                } label: {
                    Image(systemName: "play.circle")
                        .font(.title3)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .disabled(true)
                .accessibilityLabel("تشغيل " + library.surahTitle(number))
                .accessibilityValue("غير متاح: بانتظار إذن البث المكتوب من المصدر")
            }
            .foregroundStyle(WaqarPalette.ink)
            .padding(.leading, 12)
        }
    }
}
