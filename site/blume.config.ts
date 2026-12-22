import { defineConfig } from "blume";

export default defineConfig({
  title: "glyphprint",
  description:
    "Receipts on ESC/POS thermal printers in Russian and other CIS languages, in pure Dart.",
  content: {
    root: "content",
  },
  github: {
    owner: "sb-dor",
    repo: "glyphprint",
    dir: "site",
  },
  agents: {
    llmsTxt: true,
  },
  deployment: {
    site: "https://sb-dor.github.io",
    base: "/glyphprint",
  },
});
