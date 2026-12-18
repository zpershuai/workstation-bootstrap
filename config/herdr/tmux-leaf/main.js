import { View, div, svg } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { checking, closeOverlay, exec, focused, home, pickFiles, props, run, spaces, theme } from "herdr";

const actions = [
  ["open", "file-text", "预览文件…", "PDF / MD"],
  ["browser", "monitor", "打开网页…", "Ctrl+Q w"],
  ["diff", "git-compare", "查看本地改动", "Diff"],
  ["pr", "git-branch", "浏览拉取请求", "PR"],
];

async function findLeaf() {
  for (const path of [home() + "/.local/bin/leaf", "/opt/homebrew/bin/leaf", "/usr/local/bin/leaf",
    home() + "/.local/share/rex/workstation/bin/leaf"]) {
    if ((await exec("/bin/test", ["-x", path])).code === 0) return path;
  }
  const result = await exec("/usr/bin/which", ["leaf"]);
  const path = result.stdout.trim();
  if (result.code === 0 && path.startsWith("/")) return path;
  throw new Error("找不到 Leaf，请先安装");
}

export default class LeafMenu extends View {
  init(_props, cx) {
    this.focus = cx.focus_handle();
    this.focus.focus();
    this.at = 0;
    this.origin = focused();
  }

  closeMenu() {
    closeOverlay(props().overlay);
  }

  choose(id, cx) {
    if (checking() || this.busy) return;
    if (id === "browser") {
      this.closeMenu();
      run("mod.open", { name: "tmux-browser" });
      return;
    }
    this.busy = true;
    this.error = "";
    cx.notify();
    cx.spawn(async cx => {
      try {
        const origin = this.origin;
        if (!origin?.pane) throw new Error("请先选中一个终端窗格");
        const space = spaces().find(s => s.id === origin.space);
        if (!space || space.machine) throw new Error("请在本机工作区使用 Leaf");
        const argv = [await findLeaf(), id];
        if (id === "open") {
          const files = await pickFiles({ prompt: "使用 Leaf 预览", multiple: false });
          if (!files?.length) return this.closeMenu();
          argv.push(files[0]);
        }
        const now = focused();
        if (now?.pane !== origin.pane || now.space !== origin.space || now.tab !== origin.tab)
          throw new Error("窗格已切换，请重新打开菜单");
        run("terminal.open", { place: "right", folder: origin.cwd || space.folder || home(), argv });
        this.closeMenu();
      } catch (error) {
        this.busy = false;
        this.error = error.message || String(error);
        cx.notify();
      }
    });
  }

  render() {
    const t = /** @type {Record<string, `#${string}`>} */ (theme());
    return v_flex().id("leaf-menu").w_full().p(6).bg(t.popover).text_color(t.foreground)
      .track_focus(this.focus).on_key_down((e, cx) => {
        if (e.key === "escape") this.closeMenu();
        else if (e.key === "enter") this.choose(actions[this.at][0], cx);
        else if (e.key === "up" || e.key === "down") {
          this.at = (this.at + (e.key === "down" ? 1 : -1) + actions.length) % actions.length;
          cx.notify();
        } else return;
        cx.stop_propagation();
      })
      .child(h_flex().h(32).px(9).gap(7).items_center()
        .child(svg("mods/tmux-leaf/leaf.svg").size(15).text_color(t.done))
        .child(div().text_size(12).font_semibold().child("Leaf"))
        .child(div().flex_1().min_w(0).truncate().text_size(11).text_color(this.error ? t.blocked : t.muted)
          .child(this.error || (this.busy ? "正在打开…" : "右侧分屏"))))
      .children(actions.map(([id, icon, title, hint], i) =>
        h_flex().id("leaf-" + id).h(35).px(9).gap(9).items_center().rounded(6)
          .accessibility_label(title).cursor_pointer().when(i === this.at, row => row.bg(t.selected))
          .on_hover((over, cx) => { if (over && i !== this.at) { this.at = i; cx.notify(); } })
          .on_click((_, cx) => this.choose(id, cx))
          .child(svg("mods/workspace-chrome/" + icon + ".svg").size(15).text_color(t.muted))
          .child(div().flex_1().text_size(13).child(title))
          .child(div().text_size(11.5).text_color(t.muted).child(hint))));
  }
}
