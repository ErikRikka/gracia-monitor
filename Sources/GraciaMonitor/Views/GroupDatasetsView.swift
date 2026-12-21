import SwiftUI
import GraciaMonitorCore

struct GroupDatasetsView: View {
    @ObservedObject var store: MonitorStore

    private var lang: ResolvedLanguage { store.lang }

    var body: some View {
        if store.selectedGroupId == "all" {
            VStack(spacing: 8) {
                Text(lang == .ru
                    ? "Выберите конкретную группу в фильтре сверху"
                    : "Select a specific dataset group above")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.ink)
                Text(lang == .ru
                    ? "Для выбранной группы здесь отображаются датасеты и их элайнменты."
                    : "Datasets and alignments for the selected group will appear here.")
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 68)
        } else if store.isLoadingDatasets {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(lang == .ru ? "Загрузка датасетов и элайнментов..." : "Loading datasets and alignments...")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 48)
        } else if store.groupDatasets.isEmpty {
            VStack(spacing: 8) {
                Text(lang == .ru ? "В этой группе нет датасетов" : "No datasets in this group")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 68)
        } else {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(store.groupDatasets) { dataset in
                    datasetRow(dataset)
                }
            }
        }
    }

    private func datasetRow(_ dataset: DatasetAlignmentSummary) -> some View {
        let color = Theme.color(forRawStatus: dataset.status)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)

                Text(dataset.shortName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)

                if let frames = dataset.numberOfFrames {
                    Text("\(frames) fr")
                        .tabularMono(size: 10)
                        .foregroundColor(Theme.muted)
                }

                if let fps = dataset.fps, fps > 0 {
                    Text(String(format: "%.0f fps", fps))
                        .tabularMono(size: 10)
                        .foregroundColor(Theme.muted)
                }

                Spacer()

                Text(dataset.status)
                    .tabularMono(size: 10, weight: .semibold)
                    .foregroundColor(color)

                Text(DateFormatting.formatLocalShort(dataset.lastUpdatedAt, language: lang))
                    .tabularMono(size: 10)
                    .foregroundColor(Theme.muted)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                BrowserOpener.open(dataset.webURL)
            }
            .help(dataset.name)

            if !dataset.comment.isEmpty {
                Text(dataset.comment)
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.muted)
                    .lineLimit(2)
            }

            if !dataset.alignments.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(dataset.alignments) { alignment in
                        let aColor = Theme.color(forRawStatus: alignment.status)
                        HStack(spacing: 8) {
                            Circle()
                                .fill(aColor)
                                .frame(width: 5, height: 5)

                            Text(alignment.name)
                                .tabularMono(size: 11, weight: .medium)
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)

                            if let type = alignment.type ?? alignment.dataFlowName {
                                Text(type)
                                    .tabularMono(size: 9.5)
                                    .foregroundColor(Theme.muted)
                            }

                            if let cams = alignment.matchedStreamsCount {
                                Text("\(cams) cams")
                                    .tabularMono(size: 9.5)
                                    .foregroundColor(Theme.ink)
                            }

                            Spacer()

                            if let creator = alignment.creatorUsername {
                                Text(creator)
                                    .tabularMono(size: 10)
                                    .foregroundColor(Theme.dim)
                            }

                            Text(alignment.status)
                                .tabularMono(size: 9.5, weight: .semibold)
                                .foregroundColor(aColor)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Theme.well)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            BrowserOpener.open(alignment.webURL)
                        }
                    }
                }
            } else {
                Text(lang == .ru ? "Нет элайнментов" : "No alignments")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.muted)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Theme.surface)
        )
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.well)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }
}
