import assert from "node:assert/strict";
import { route } from "../config/herdr/workstation-browser/route.js";

const hosts = "# Chrome only\n DMS.alibaba-inc.com. # exact\n";
assert.deepEqual(route("3000", "leaf", hosts), { url: "http://localhost:3000", mode: "leaf" });
assert.equal(route("localhost:8080/test", "leaf", hosts).url, "http://localhost:8080/test");
assert.equal(route("[::1]:9000", "leaf", hosts).url, "http://[::1]:9000");
assert.equal(route("example.com", "chrome", hosts).mode, "chrome");
assert.equal(route("dms.alibaba-inc.com", "leaf", null).mode, "chrome");
assert.equal(route("https://DMS.alibaba-inc.com.:443/?x=1", "leaf", hosts).mode, "chrome");
for (const site of ["sub.dms.alibaba-inc.com", "dms.alibaba-inc.com.example.org", "example.org/#dms.alibaba-inc.com"]) {
  assert.equal(route(site, "leaf", hosts).mode, "leaf");
}
for (const bad of ["", "70000", "javascript:alert(1)", "file:///etc", "https://a@b", "a b", "a\\b", "a\nb"]) {
  assert.throws(() => route(bad, "leaf", hosts));
}
console.log("Herdr browser routing passed");
