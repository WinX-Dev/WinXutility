import express from "express";
import type { Request, Response } from "express";
import path from "node:path";

const ROOT = process.cwd();
const PORT = Number(process.env.PORT) || 3000;

async function createApp() {
  const app = express();
  const isProd = process.env.NODE_ENV === "production";
  const distDir = path.resolve(ROOT, "dist");
  const scriptDir = isProd ? distDir : path.resolve(ROOT, "public");

  const sendPowerShellScript = (fileName: string) => (_req: Request, res: Response) => {
    res.setHeader("Content-Type", "text/plain; charset=utf-8");
    res.setHeader("X-Content-Type-Options", "nosniff");
    res.setHeader("Cache-Control", "no-cache");
    res.sendFile(path.join(scriptDir, fileName));
  };

  app.get("/win", sendPowerShellScript("win"));
  app.get("/run.ps1", sendPowerShellScript("run.ps1"));
  app.get("/favicon.ico", (_req: Request, res: Response) => {
    res.setHeader("Content-Type", "image/x-icon");
    res.setHeader("Cache-Control", "public, max-age=86400");
    res.sendFile(path.join(scriptDir, "downloads", "WinX.ico"));
  });

  app.use("/downloads", (req: Request, res: Response, next) => {
    res.setHeader("X-Content-Type-Options", "nosniff");
    res.setHeader("Cache-Control", "no-store, no-cache, must-revalidate");
    if (req.path.endsWith(".sha256")) {
      res.setHeader("Content-Type", "text/plain; charset=utf-8");
    }
    next();
  });

  if (!isProd) {
    const { createServer: createViteServer } = await import("vite");
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: "spa",
    });
    app.use(vite.middlewares);
  } else {
    app.use(express.static(distDir));
    app.get("*", (_req: Request, res: Response) => {
      res.sendFile(path.join(distDir, "index.html"));
    });
  }

  const server = app.listen(PORT, "0.0.0.0", () => {
    console.log(`WinX Utility server listening on http://localhost:${PORT}`);
  });

  process.on("SIGINT", () => {
    server.close(() => process.exit(0));
  });
  process.on("SIGTERM", () => {
    server.close(() => process.exit(0));
  });
}

createApp();
