import { expect, test } from "vitest";
import { text } from "./message";

test("shows the message", () => {
  expect(text({ message: "hi" })).toBe("hi");
});
