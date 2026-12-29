import SwiftUI

struct UpgradeView: View {
    @ObservedObject var engine: ClickEngine
    let upgrade: Upgrade
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "sparkles").font(.title2).foregroundStyle(ClickerTheme.accent)
                VStack(alignment: .leading, spacing: 6) {
                    Text(engine.t("已更新至 v\(upgrade.id)", "Updated to v\(upgrade.id)")).font(.title2.bold())
                    if let previous = upgrade.previous {
                        Text(engine.t("自 v\(previous) 以来的更新", "Changes since v\(previous)")).foregroundStyle(.secondary)
                    }
                }
            }
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(upgrade.sections, id: \.version) { group in
                        HStack {
                            Text("v\(group.version)").font(.headline)
                            Spacer()
                            Link(destination: AppRelease.releases.appending(path: "tag/v\(group.version)")) {
                                HStack(spacing: 4) {
                                    Text(engine.t("详情", "Details"))
                                    Image(systemName: "arrow.up.right.square")
                                }
                            }.foregroundStyle(.secondary)
                        }
                        ForEach(group.changes.indices, id: \.self) { index in
                            change(group.changes[index])
                        }
                    }
                }.padding(.trailing, 4)
            }.frame(height: 208)
            Divider()
            HStack {
                Spacer()
                Link(engine.t("查看完整更新内容", "All Release Notes"), destination: AppRelease.releases)
                    .buttonStyle(ClickButtonStyle(.outline, height: 32))
                Button(engine.t("知道了", "Got It")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(ClickButtonStyle(.primary, height: 32))
            }
        }.padding(24).frame(width: 468).background(ClickerTheme.surface)
    }

    private func change(_ line: String) -> some View {
        let kinds = [engine.t("新增", "Added"), engine.t("优化", "Improved"), engine.t("修复", "Fixed")]
        let separator = engine.t("：", ": ")
        let kind = kinds.first { line.hasPrefix($0 + separator) }
        let color = kind == kinds[0] ? ClickerTheme.accent : Color.secondary
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let kind {
                Text(kind).font(.caption.weight(.medium)).foregroundStyle(color)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
                    .fixedSize()
            }
            Text(kind.map { String(line.dropFirst($0.count + separator.count)) } ?? line)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
