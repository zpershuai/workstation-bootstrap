import { View, div } from "gpui-kit";
import { h_flex, Input, InputState, v_flex } from "gpui-base";
import { appHome, checking, closeOverlay, exec, focused, home, props, readTextFile, run, spaces, theme } from "herdr";
import { route } from "./route.js";

export default class Browser extends View {
  init(_props, cx) {
    this.handle = cx.focus_handle();
    this.input = InputState.new({ value: "", placeholder: "localhost:3000、端口或网址" });
    this.input.on("submit", (_, cx) => this.open("leaf", cx));
    this.input.on("change", (_, cx) => { this.error = ""; cx.notify(); });
    this.input.focus();
  }

  dismiss() {
    closeOverlay(props().overlay);
  }

  open(mode, cx) {
    if (checking() || this.busy) return;
    const origin = focused();
    const value = this.input.value();
    this.busy = true;
    cx.notify();
    cx.spawn(async cx => {
      try {
        const list = await readTextFile(home() + "/.config/leaf/chrome-allowlist.txt");
        const target = route(value, mode, list);
        if (target.mode === "chrome") {
          const result = await exec("/usr/bin/open", ["-a", "Google Chrome", target.url]);
          if (result.code !== 0) throw new Error("无法启动 Google Chrome");
        } else {
          if (!origin?.pane) throw new Error("请先选中一个终端窗格");
          const space = spaces().find(item => item.id === origin.space);
          if (!space || space.machine) throw new Error("仅支持本机分屏，远程工作区请使用本机 Chrome");
          if (focused()?.pane !== origin.pane) throw new Error("当前窗格已切换，请重试");
          // Herdr owns the split. Pass the address as a single argument, never as shell input.
          const argv = ["/bin/bash", appHome() + "/mods/tmux-browser/leaf-webkit.sh", target.url];
          run("pane.split", { direction: "right", pane: origin.pane, argv });
        }
        this.dismiss();
      } catch (error) {
        this.busy = false;
        this.error = error.message || String(error);
        cx.notify();
      }
    });
  }

  render() {
    const t = /** @type {Record<string, `#${string}`>} */ (theme());
    const button = (mode, text, primary = false) => h_flex().id(mode).h(32).px(12)
      .items_center().justify_center().rounded(7).cursor_pointer()
      .bg(primary ? t.solid : t.raised).text_color(primary ? t.solid_foreground : t.foreground)
      .hover(s => s.opacity(0.82)).on_click((_, cx) => this.open(mode, cx)).child(text);
    return v_flex().p(18).gap(12).bg(t.popover).text_color(t.foreground).text_size(13)
      .track_focus(this.handle).on_key_down((e, cx) => {
        if (e.key === "escape") { cx.stop_propagation(); this.dismiss(); }
      })
      .child(div().font_semibold().text_size(16).child("打开网页"))
      .child(Input.new(this.input).id("address").h(38).px(10).rounded(7)
        .bg(t.surface).border_1().border_color(t.input))
      .child(div().text_color(this.error ? t.blocked : t.muted)
        .child(this.error || (this.busy ? "正在打开…" : "回车在右侧打开，白名单中的网站自动使用 Chrome。")))
      .child(h_flex().justify_end().gap(8)
        .child(button("chrome", "Chrome")).child(button("leaf", "Leaf", true)));
  }
}
