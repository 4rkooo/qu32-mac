import SwiftUI
import MixCore

/// Rehearsal DCAs. Only free slots accept membership edits.
struct GroupsView: View {
    @Binding var groups: RehearsalGroups
    let name: (Int) -> String

    @State private var slot = 1
    @State private var label = ""
    @State private var selection = Set<Int>()
    @State private var problem: String?

    private var group: DCAGroup? { groups.slots[slot] }
    private var members: Set<Int> { group?.members ?? selection }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("DCA groups").font(.system(size: 17, weight: .bold))
                Spacer()
                Text("MANUAL SETUP  ·  SIMULATOR").foregroundColor(Color.gold)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
            }
            HStack(spacing: 6) {
                ForEach(1...4, id: \.self) { slotButton($0) }
            }
            if let group { controls(group) } else { setup }
            GeometryReader { proxy in
                let columns = proxy.size.width >= 860 ? 8 : 4
                let rows = 32 / columns
                let visibleRows = min(CGFloat(rows), max(1, floor((proxy.size.height + 6) / 38)))
                let height = (proxy.size.height + 6) / visibleRows - 6
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(0..<rows, id: \.self) { row in
                            HStack(spacing: 6) {
                                ForEach(1...columns, id: \.self) { index in
                                    inputButton(row * columns + index).frame(height: max(32, height))
                                }
                            }
                        }
                    }
                }
            }
            Text(problem ?? hint)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(problem == nil ? Color.mutedText : Color.gold)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
    }

    private var hint: String {
        guard let group else {
            return "Select inputs and name this group. Assignments lock until the simulator restarts."
        }
        let action = group.muted ? "Unmute" : "Mute"
        return "Try “\(action) \(group.name) DCA”. Group mutes affect the room, monitors and stream."
    }

    private func slotButton(_ number: Int) -> some View {
        let item = groups.slots[number]
        let selected = slot == number
        return Button {
            slot = number
            problem = nil
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("DCA \(number)").font(.system(size: 11, weight: .bold, design: .monospaced))
                    Spacer(minLength: 2)
                    if item?.muted == true {
                        Text("MUTED").font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white).padding(3).background(Color(rgb: 0xc12b42)).cornerRadius(3)
                    } else {
                        Image(systemName: item == nil ? "plus" : "lock.fill").font(.caption)
                    }
                }
                Text(item?.name ?? "Free").font(.system(size: 14, weight: .bold)).lineLimit(1)
            }
            .padding(.horizontal, 9).frame(maxWidth: .infinity, minHeight: 54)
            .foregroundColor(selected ? Color.desk : item == nil ? Color.mutedText : .white)
            .background(selected ? Color.focus : Color.panel).cornerRadius(5)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(item?.name ?? "Set up DCA \(number)")
    }

    private func controls(_ item: DCAGroup) -> some View {
        HStack {
            Text(item.name).font(.headline).lineLimit(1)
            Text("·  \(item.members.count) of 32 inputs").foregroundColor(Color.mutedText)
            Spacer()
            Button {
                groups.setMuted(!item.muted, slot: item.slot)
            } label: {
                Text(item.muted ? "UNMUTE DCA \(item.slot)" : "MUTE DCA \(item.slot)")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 132, height: 32)
                    .background(item.muted ? Color(rgb: 0xc12b42) : Color.line).cornerRadius(5)
            }
            .buttonStyle(.plain)
            .help("Affects all assigned inputs in every mix")
        }
    }

    private var setup: some View {
        HStack(spacing: 10) {
            TextField("Group name", text: $label).textFieldStyle(.roundedBorder)
                .onChange(of: label) { _ in problem = nil }
            Text("\(selection.count) of 32 inputs").foregroundColor(Color.mutedText)
            Button {
                do {
                    var updated = groups
                    try updated.assign(slot: slot, name: label, members: selection)
                    groups = updated
                    selection.removeAll()
                    label = ""
                    problem = nil
                } catch {
                    problem = error.localizedDescription
                }
            } label: {
                Text("ASSIGN DCA \(slot)").font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color.desk).frame(width: 132, height: 32)
                    .background(Color.signal).cornerRadius(5)
            }
            .buttonStyle(.plain)
            .disabled(selection.isEmpty || label.isEmpty)
            .opacity(selection.isEmpty || label.isEmpty ? 0.5 : 1)
        }
    }

    @ViewBuilder
    private func inputButton(_ channel: Int) -> some View {
        let selected = members.contains(channel)
        let color = group?.muted == true ? Color(rgb: 0xff879a) : Color.signal
        let title = name(channel)
        let content = HStack(spacing: 6) {
            Text(String(format: "%02d", channel)).font(.system(size: 11, weight: .bold, design: .monospaced))
            Text(title).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7).frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundColor(selected ? Color.desk : Color.mutedText)
        .background(selected ? color : Color.panel).cornerRadius(5)
        .help("Input \(channel) · \(title)")
        if group == nil {
            Button {
                if selected { selection.remove(channel) } else { selection.insert(channel) }
                problem = nil
            } label: { content }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            content.accessibilityElement(children: .combine)
                .accessibilityValue(selected ? "Assigned" : "Unassigned")
        }
    }
}
