import assert from "node:assert/strict";
import test from "node:test";
import { parseXmltvNowNext } from "../xmltv.js";

test("XMLTV keeps entity-looking text inside CDATA literal", () => {
  const xml = [
    '<programme start="20261217200000 +0000" stop="20261217210000 +0000" channel="news">',
    "<title><![CDATA[Literal &amp;lt;tag&amp;gt; and &amp;]]></title>",
    "</programme>",
  ].join("");
  const guide = parseXmltvNowNext(xml, Date.UTC(2026, 11, 17, 20, 30));
  assert.equal(guide.get("news")?.now?.title, "Literal &amp;lt;tag&amp;gt; and &amp;");
});

test("XMLTV does not treat literal placeholder-looking title text as a CDATA token", () => {
  const xml = [
    '<programme start="20261217200000 +0000" stop="20261217210000 +0000" channel="news">',
    "<title>__DRIFT_CDATA_SECTION_0__ stays visible</title>",
    "</programme>",
  ].join("");
  const guide = parseXmltvNowNext(xml, Date.UTC(2026, 11, 17, 20, 30));
  assert.equal(guide.get("news")?.now?.title, "__DRIFT_CDATA_SECTION_0__ stays visible");
});
