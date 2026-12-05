// Two renders of the matrix compared picture by picture (./check.sh compare <before> <after>), with the tolerance of
// playwright.config.mjs: the pictures of <after> against those of <before> as references. A picture in only one of
// the two is a difference too.
import { test, expect } from "@playwright/test";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";

const reference = process.env.WESTRON_COMPARE_REFERENCE;
const actual = process.env.WESTRON_COMPARE_ACTUAL;

test.skip(!reference || !actual, "compare runs through ./check.sh compare <before> <after>");

function pictures(directory) {
  const found = [];
  const walk = (path) => {
    for (const name of readdirSync(path).sort()) {
      const child = join(path, name);
      if (statSync(child).isDirectory()) walk(child);
      else if (name.endsWith(".png")) found.push(relative(directory, child));
    }
  };
  walk(directory);
  return found;
}

test("compare", async () => {
  const before = pictures(reference);
  const after = pictures(actual);
  expect.soft(before.filter((path) => !after.includes(path)), "pictures only in the first render").toEqual([]);
  for (const path of after) {
    expect.soft(readFileSync(join(actual, path)), path).toMatchSnapshot(path.split("/"));
  }
});
