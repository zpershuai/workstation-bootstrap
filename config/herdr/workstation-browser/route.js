// Only handle addresses explicitly entered in the dialog. No global link interception.
export function route(input, mode, allowlist) {
  let url = input.trim();
  if (!url) throw new Error("请输入网址或本地端口");
  if (/^\d+$/.test(url)) url = "http://localhost:" + url;
  if (!url.includes("://")) {
    const local = /^(localhost(?:[/:]|$)|127\.|\[::1\])/i.test(url);
    url = (local ? "http://" : "https://") + url;
  }
  const match = /^https?:\/\/([a-z0-9_.-]+|\[[a-f0-9:]+\])(?::(\d+))?(?:[/?#]|$)/i.exec(url);
  if (!match || /[\s\\\x00-\x1f]/.test(url) || Number(match[2]) > 65535) {
    throw new Error("请输入有效的 HTTP 或 HTTPS 地址");
  }
  const host = match[1].toLowerCase().replace(/\.$/, "");
  const hosts = (allowlist ?? "dms.alibaba-inc.com").split("\n")
    .map(line => line.split("#")[0].trim().toLowerCase().replace(/\.$/, ""))
    .filter(Boolean);
  return { url, mode: hosts.includes(host) ? "chrome" : mode };
}
