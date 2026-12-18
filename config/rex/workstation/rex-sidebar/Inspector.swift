import AppKit
import SwiftUI

// Use the property wrapper on Command Line Tools installs without SwiftUIMacros.
private typealias LocalState<Value> = SwiftUI.State<Value>

struct Item: Decodable, Identifiable {
  let id, label: String
  let status: String?
  let toggle: Bool
}

struct Group: Decodable, Identifiable {
  let id, name: String
  let done, total: Int?
  let commands: [String: String]?
  let items: [Item]
}

struct Snapshot: Decodable {
  let revision: Int
  let mode, title, cwd, empty, notice: String
  let sections: [Group]
  let canCommit: Bool
  let confirm, selected, preview: String?
  var git: Bool { mode == "changes" }
  var parts: [String] { title.components(separatedBy: "  ·  ") }
}

final class Model: ObservableObject {
  @Published var view: Snapshot?
  @Published var error = ""
  @Published var draft = ""

  func receive(_ data: Data) {
    do {
      let next = try JSONDecoder().decode(Snapshot.self, from: data)
      if next.cwd != view?.cwd || (view?.confirm != nil && next.confirm == nil && next.notice != "" && !next.canCommit) {
        draft = ""
      }
      error = ""
      view = next
    } catch {
      self.error = (try? JSONDecoder().decode([String:String].self, from: data))?["error"] ?? error.localizedDescription
      view = nil
    }
  }

  func send(_ action: String, _ id: String = "") {
    let request: [String:Any] = ["action": action, "revision": view?.revision ?? 0,
                                 "id": id, "message": action == "commit" ? draft : ""]
    if var data = try? JSONSerialization.data(withJSONObject: request) {
      data.append(10)
      FileHandle.standardOutput.write(data)
    }
  }
}

private let accent = Color(red: 0.49, green: 0.69, blue: 1)
private let muted = Color.white.opacity(0.52)
private let surface = Color(red: 0.095, green: 0.098, blue: 0.115)

struct IconButton: View {
  let icon, hint: String
  let action: () -> Void
  @LocalState private var hover = false
  init(_ icon: String, _ hint: String, action: @escaping () -> Void) {
    self.icon = icon; self.hint = hint; self.action = action
  }
  var body: some View {
    Button(action: action) {
      Image(systemName: icon).frame(width: 23, height: 23).contentShape(Rectangle())
    }
    .buttonStyle(.plain).foregroundStyle(hover ? Color.white : muted)
    .background(.white.opacity(hover ? 0.09 : 0), in: RoundedRectangle(cornerRadius: 5))
    .onHover { hover = $0 }.help(hint).accessibilityLabel(hint)
  }
}

struct OutlineGroup: View {
  @ObservedObject var model: Model
  let group: Group
  let selected: String?
  @LocalState private var expanded: Bool
  @LocalState private var copied = ""
  init(_ model: Model, _ group: Group, _ selected: String?, _ expanded: Bool) {
    self.model = model; self.group = group; self.selected = selected
    _expanded = State(initialValue: expanded)
  }

  var body: some View {
    VStack(spacing: 1) {
      Button { expanded.toggle() } label: {
        HStack(spacing: 7) {
          Image(systemName: expanded ? "chevron.down" : "chevron.right")
            .font(.system(size: 10, weight: .semibold)).foregroundStyle(muted).frame(width: 11)
          Text(group.name).fontWeight(.semibold).lineLimit(2).truncationMode(.middle)
          Spacer(minLength: 0)
          if let total = group.total, let done = group.done {
            if total > 0 {
              ProgressView(value: Double(done), total: Double(total)) {
                EmptyView()
              }.progressViewStyle(.circular).controlSize(.mini).tint(done == total ? .green : accent)
            }
            Text(total == 0 ? "Draft" : "\(done)/\(total)").font(.caption.monospacedDigit()).foregroundStyle(muted)
          } else {
            Text("\(group.items.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
              .padding(.horizontal, 6).padding(.vertical, 2).background(.white.opacity(0.07), in: Capsule())
          }
        }.padding(.horizontal, 8).frame(minHeight: 30).contentShape(Rectangle())
      }.buttonStyle(.plain).help(group.name)
      if expanded {
        ForEach(group.items) { item in
          FileRow(model: model, item: item, staged: group.id == "Staged", selected: item.id == selected)
        }
        if let commands = group.commands, !commands.isEmpty {
          HStack(spacing: 12) {
            Image(systemName: "doc.on.doc").foregroundStyle(muted)
            ForEach(["a", "v", "x"], id: \.self) { key in
              if let command = commands[key] {
                Button(copied == key ? "Copied" : (["a":"Apply","v":"Verify","x":"Archive"][key]!)) {
                  NSPasteboard.general.clearContents()
                  NSPasteboard.general.setString(command, forType: .string)
                  copied = key
                  DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = "" }
                }.buttonStyle(.plain).foregroundStyle(accent).help("Copy " + command)
              }
            }
            Spacer()
          }.font(.caption).padding(.leading, 26).padding(.vertical, 8)
        }
      }
    }
  }
}

struct FileRow: View {
  @ObservedObject var model: Model
  let item: Item
  let staged, selected: Bool
  @LocalState private var hover = false
  var task: Bool { item.status == "done" || item.status == "todo" }
  var done: Bool { item.status == "done" }
  var body: some View {
    HStack(spacing: 5) {
      if task {
        IconButton(done ? "checkmark.square.fill" : "square", done ? "Reopen task" : "Complete task") {
          model.send("toggle", item.id)
        }
      } else {
        Image(systemName: item.status == nil ? "doc.text" : "doc").frame(width: 23).foregroundStyle(muted)
      }
      Button { model.send("preview", selected ? "" : item.id) } label: {
        HStack(spacing: 5) {
          if task {
            Text(item.label).foregroundStyle(done ? muted : Color.primary).lineLimit(2)
          } else {
            let path = item.label as NSString
            Text(path.lastPathComponent).lineLimit(1).truncationMode(.middle).layoutPriority(1)
            if !path.deletingLastPathComponent.isEmpty {
              Text(path.deletingLastPathComponent).lineLimit(1).truncationMode(.head).font(.caption).foregroundStyle(muted)
            }
          }
          Spacer(minLength: 1)
          if !task, let status = item.status {
            Text(status).font(.caption.weight(.semibold)).foregroundStyle(
              status == "D" || status == "!" ? Color.red : status == "M" ? .orange : .green)
          }
        }.frame(minHeight: 27).contentShape(Rectangle())
      }.buttonStyle(.plain).help(item.label)
      if !task && item.toggle {
        IconButton(staged ? "minus" : "plus", staged ? "Unstage" : "Stage") { model.send("toggle", item.id) }
      }
    }.padding(.leading, 19).padding(.trailing, 6).padding(.vertical, 1)
      .background(selected ? accent.opacity(0.20) : .white.opacity(hover ? 0.055 : 0), in: RoundedRectangle(cornerRadius: 6))
      .onHover { hover = $0 }
  }
}

struct InspectorView: View {
  @ObservedObject var model: Model

  func tab(_ name: String, _ icon: String, _ id: String) -> some View {
    let active = model.view?.mode == id
    return Button { model.send(id) } label: {
      Label(name, systemImage: icon).fontWeight(active ? .medium : .regular)
        .foregroundStyle(active ? Color.white : muted).padding(.horizontal, 9).frame(height: 28)
        .background(.white.opacity(active ? 0.10 : 0), in: RoundedRectangle(cornerRadius: 7))
        .contentShape(Rectangle())
    }.buttonStyle(.plain).disabled(model.view?.confirm != nil)
  }

  func list(_ view: Snapshot) -> some View {
    ScrollView {
      LazyVStack(spacing: 6) {
        if view.sections.isEmpty {
          VStack(spacing: 9) {
            Image(systemName: view.empty == "Working tree clean" ? "checkmark.circle" : "tray")
              .font(.system(size: 25, weight: .light))
            Text(view.empty).multilineTextAlignment(.center).textSelection(.enabled)
          }.foregroundStyle(.secondary).padding(.top, 54).padding(.horizontal, 16)
        }
        ForEach(view.sections) { group in
          OutlineGroup(model, group, view.selected, view.git || view.sections.count == 1)
        }
      }.padding(7)
    }.id(view.cwd + "/" + view.mode).frame(minHeight: 86)
  }

  func detail(_ view: Snapshot, _ preview: String) -> some View {
    VStack(spacing: 0) {
      HStack {
        let item = view.sections.lazy.flatMap(\.items).first { $0.id == view.selected }
        Text(item?.label ?? "Preview").font(.caption.weight(.medium)).lineLimit(1).truncationMode(.middle)
        Spacer()
        IconButton("xmark", "Close preview") { model.send("preview") }
      }.padding(.horizontal, 12).frame(height: 32)
      ScrollView {
        Text(styled(preview, git: view.git))
          .font(view.git ? .system(size: 12, design: .monospaced) : .system(size: 13))
          .lineSpacing(3).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(12)
      }.background(.black.opacity(0.15))
    }.frame(minHeight: 110, idealHeight: 260)
  }

  func styled(_ text: String, git: Bool) -> AttributedString {
    var output = AttributedString()
    for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
      var value = AttributedString(String(line) + "\n")
      if git && line.hasPrefix("+") { value.foregroundColor = .green }
      else if git && line.hasPrefix("-") { value.foregroundColor = .red }
      else if line.hasPrefix("@@") || line.hasPrefix("#") { value.foregroundColor = accent }
      output.append(value)
    }
    return output
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 2) {
        tab("Changes", "point.3.connected.trianglepath.dotted", "changes")
        tab("OpenSpec", "checklist", "openspec")
        Spacer(minLength: 0)
        IconButton("arrow.clockwise", "Refresh") { model.send("refresh") }.disabled(model.view?.confirm != nil)
        IconButton("xmark", "Close sidebar") { NSApp.terminate(nil) }
      }.padding(.horizontal, 8).frame(height: 43).background(.black.opacity(0.23))
      Divider()
      if let view = model.view {
        HStack(spacing: 6) {
          Image(systemName: "folder").foregroundStyle(muted)
          Text(view.parts[0]).fontWeight(.medium).lineLimit(1).truncationMode(.middle).help(view.cwd)
          Spacer(minLength: 4)
          if view.git, let branch = view.parts.dropFirst().first {
            Image(systemName: "arrow.triangle.branch").foregroundStyle(muted)
            Text(branch).lineLimit(1).truncationMode(.middle).foregroundStyle(muted)
          } else {
            Text("\(view.sections.count) active").foregroundStyle(muted)
          }
        }.padding(.horizontal, 14).frame(height: 37)
        Divider()
        VSplitView {
          list(view)
          if let preview = view.preview { detail(view, preview).id(view.selected) }
        }.disabled(view.confirm != nil)
        if !view.notice.isEmpty {
          HStack {
            Text(view.notice).lineLimit(3).help(view.notice).textSelection(.enabled)
            Spacer()
            IconButton("xmark", "Dismiss") { model.send("refresh") }
          }.font(.caption).padding(.horizontal, 10).padding(.vertical, 4).background(accent.opacity(0.10))
        }
        if view.canCommit {
          Divider()
          if let message = view.confirm {
            VStack(alignment: .leading, spacing: 9) {
              Text("Commit staged changes?").bold()
              Text(message).lineLimit(4)
              HStack { Spacer()
                Button("Cancel") { model.send("cancel") }
                Button("Confirm commit") { model.send("confirm") }.buttonStyle(.borderedProminent)
              }
            }.padding(12)
          } else {
            HStack {
              TextField("Commit message", text: $model.draft).textFieldStyle(.roundedBorder)
              Button("Commit…") { model.send("commit") }
                .disabled(model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.padding(10)
          }
        }
      } else {
        Spacer()
        if model.error.isEmpty { ProgressView().controlSize(.small) }
        else { Text(model.error).foregroundStyle(.secondary).padding() }
        Spacer()
      }
    }.font(.system(size: 13)).background(surface).preferredColorScheme(.dark)
      .frame(minWidth: 300, maxWidth: .infinity, minHeight: 380, maxHeight: .infinity)
  }
}
