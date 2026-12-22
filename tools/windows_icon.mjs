// Prepare a copy of the Godot Windows template before Godot embeds its PCK.
// Run from the project root after installing resedit in build/windows-icon.
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { pathToFileURL } from "node:url";
import { resolve } from "node:path";

const require = createRequire(resolve("build/windows-icon/package.json"));
const { NtExecutable, NtExecutableResource, Data, Resource } =
  await import(pathToFileURL(require.resolve("resedit")).href);
const exe = NtExecutable.from(readFileSync("build/templates/windows_release_x86_64.exe"));
const res = NtExecutableResource.from(exe);
const icon = Data.IconFile.from(readFileSync("build/windows-icon/passport.ico"));
for (const group of Resource.IconGroupEntry.fromEntries(res.entries)) {
  Resource.IconGroupEntry.replaceIconsForResource(
    res.entries, group.id, group.lang, icon.icons.map(item => item.data)
  );
}
const title = "Goh Educate Yourself";
const version = Resource.VersionInfo.fromEntries(res.entries)[0];
const [major, minor, patch] = process.argv[2].split(".").map(Number);
version.setFileVersion(major, minor, patch, 0, 1033);
version.setProductVersion(major, minor, patch, 0, 1033);
version.setStringValues({lang: 1033, codepage: 1200}, {
  FileDescription: title, ProductName: title, OriginalFilename: "GohEducateYourself.exe"
});
version.outputToResourceEntries(res.entries);
res.outputResource(exe);
writeFileSync("build/windows-icon/goh.exe", Buffer.from(exe.generate()));
