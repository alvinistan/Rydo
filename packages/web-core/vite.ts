import tailwindcss from "@tailwindcss/vite";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";

/** One Vite setup for the three web apps. The API is reached through the same address as in production. */
export function webAppConfig(port: number) {
  const target = process.env.API_URL ?? "http://localhost:8080";
  const proxy = { "/api": { target, ws: true }, "/actuator/health": target };
  return defineConfig({
    plugins: [react(), tailwindcss()],
    server: { port, strictPort: true, proxy },
    preview: { port, strictPort: true, proxy },
  });
}
