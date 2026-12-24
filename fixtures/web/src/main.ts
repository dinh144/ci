import { text } from "./message";

const response = await fetch("/api/hello");
document.querySelector("#message")!.textContent = text(await response.json());
