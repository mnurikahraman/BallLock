import React from "react";
import { AbsoluteFill, Img, random, staticFile, useVideoConfig } from "remotion";
import { CYAN, FONT, GOLD, INK, Phone } from "./parts";

export type StoreShotProps = {
  index: number;
  shot: string;
  line1: string;
  line2: string;
  tilt: number;
  /** Optional round zoom onto the dial (x, y as fractions of the screenshot). */
  zoom?: { x: number; y: number; d: number; side: "left" | "right" };
  badge?: string;
};

export const STORE_W = 1320;
export const STORE_H = 2868;
export const STORE_COUNT = 7;

const BLOBS = [
  { x: 0.2, y: 0.18, r: 1.2, c: "#1D47B8" },
  { x: 1.1, y: 0.75, r: 1.1, c: "#0E6E9A" },
  { x: 1.9, y: 0.2, r: 1.1, c: "#B8541D" },
  { x: 2.6, y: 0.8, r: 1.2, c: "#6A2BB8" },
  { x: 3.5, y: 0.2, r: 1.1, c: "#0F7A55" },
  { x: 4.4, y: 0.75, r: 1.2, c: "#6A2BB8" },
  { x: 5.3, y: 0.2, r: 1.1, c: "#1D47B8" },
  { x: 6.2, y: 0.75, r: 1.2, c: "#A8861A" },
  { x: 6.9, y: 0.2, r: 1.0, c: "#0E6E9A" },
];

/** One wide backdrop shared by all shots; each shot shows its own slice so the set reads as a strip. */
const Panorama: React.FC<{ index: number }> = ({ index }) => {
  const { width: W, height: H } = useVideoConfig();
  const total = W * STORE_COUNT;
  const wave = (phase: number, amp: number, base: number) => {
    let d = `M 0 ${base}`;
    for (let x = 0; x <= total; x += 40) {
      d += ` L ${x} ${base + Math.sin(x / 700 + phase) * amp + Math.sin(x / 260 + phase * 2) * amp * 0.25}`;
    }
    return d;
  };
  const sparks = new Array(140).fill(0).map((_, i) => {
    const size = 3 + random(`r${i}`) * 7;
    const gold = i % 4 === 0;
    return (
      <div
        key={i}
        style={{
          position: "absolute",
          left: random(`x${i}`) * total,
          top: random(`y${i}`) * H,
          width: size,
          height: size,
          borderRadius: size,
          background: gold ? GOLD : CYAN,
          opacity: 0.35 + random(`o${i}`) * 0.5,
          boxShadow: `0 0 ${size * 3}px ${gold ? GOLD : CYAN}`,
        }}
      />
    );
  });
  return (
    <AbsoluteFill style={{ background: "#050A1E", overflow: "hidden" }}>
      <div style={{ position: "absolute", left: -index * W, top: 0, width: total, height: H }}>
        {BLOBS.map((b, i) => (
          <div
            key={i}
            style={{
              position: "absolute",
              width: W * b.r * 1.4,
              height: W * b.r * 1.4,
              left: b.x * W - W * b.r * 0.7,
              top: b.y * H - W * b.r * 0.7,
              borderRadius: "50%",
              background: `radial-gradient(circle, ${b.c} 0%, transparent 66%)`,
              opacity: 0.95,
            }}
          />
        ))}
        <AbsoluteFill
          style={{
            backgroundImage:
              "repeating-linear-gradient(135deg, rgba(56,225,255,0.06) 0 3px, transparent 3px 120px)",
          }}
        />
        <svg width={total} height={H} style={{ position: "absolute", inset: 0 }}>
          <defs>
            <filter id="glow" x="-10%" y="-50%" width="120%" height="200%">
              <feGaussianBlur stdDeviation="9" result="b" />
              <feMerge>
                <feMergeNode in="b" />
                <feMergeNode in="SourceGraphic" />
              </feMerge>
            </filter>
          </defs>
          <path d={wave(0, 260, H * 0.62)} stroke={CYAN} strokeWidth={6} fill="none" opacity={0.55} filter="url(#glow)" />
          <path d={wave(2.2, 200, H * 0.7)} stroke={GOLD} strokeWidth={5} fill="none" opacity={0.45} filter="url(#glow)" />
          <path d={wave(4.1, 320, H * 0.55)} stroke="#FF4D6D" strokeWidth={4} fill="none" opacity={0.35} filter="url(#glow)" />
        </svg>
        {sparks}
      </div>
    </AbsoluteFill>
  );
};

/** Glossy game ball with a highlight and coloured glow. */
const Ball: React.FC<{ x: number; y: number; d: number; color: string; blur?: number }> = ({ x, y, d, color, blur = 0 }) => (
  <div
    style={{
      position: "absolute",
      left: x - d / 2,
      top: y - d / 2,
      width: d,
      height: d,
      borderRadius: "50%",
      background: `radial-gradient(circle at 34% 30%, #ffffff 0%, ${color} 22%, ${color} 55%, #120008 100%)`,
      boxShadow: `0 0 ${d * 0.6}px ${color}, 0 ${d * 0.15}px ${d * 0.3}px rgba(0,0,0,0.5)`,
      filter: blur ? `blur(${blur}px)` : undefined,
    }}
  />
);

const BALL_SETS: { x: number; y: number; d: number; c: string; blur?: number }[][] = [
  [{ x: 0.1, y: 0.42, d: 150, c: "#FF2D4B" }, { x: 0.92, y: 0.6, d: 110, c: "#FF2D4B" }, { x: 0.86, y: 0.3, d: 60, c: "#FF2D4B", blur: 3 }],
  [{ x: 0.9, y: 0.4, d: 140, c: "#FFC21F" }, { x: 0.08, y: 0.68, d: 120, c: "#FF2D4B" }, { x: 0.15, y: 0.3, d: 56, c: "#FFC21F", blur: 3 }],
  [{ x: 0.1, y: 0.4, d: 140, c: "#FFC21F" }, { x: 0.9, y: 0.52, d: 120, c: "#5FD8FF" }, { x: 0.12, y: 0.75, d: 90, c: "#2A2A3A" }],
  [{ x: 0.9, y: 0.36, d: 140, c: "#B04DFF" }, { x: 0.1, y: 0.62, d: 120, c: "#FF2D4B" }, { x: 0.84, y: 0.78, d: 64, c: "#B04DFF", blur: 3 }],
  [{ x: 0.1, y: 0.4, d: 140, c: "#B04DFF" }, { x: 0.9, y: 0.66, d: 120, c: "#FF2D4B" }, { x: 0.9, y: 0.3, d: 60, c: "#FFC21F", blur: 3 }],
  [{ x: 0.9, y: 0.42, d: 140, c: "#FF2D4B" }, { x: 0.09, y: 0.6, d: 120, c: "#FFC21F" }, { x: 0.14, y: 0.32, d: 56, c: "#FF2D4B", blur: 3 }],
  [{ x: 0.1, y: 0.44, d: 140, c: "#FFC21F" }, { x: 0.9, y: 0.62, d: 120, c: "#FF2D4B" }, { x: 0.88, y: 0.3, d: 60, c: "#FFC21F", blur: 3 }],
];

export const StoreShot: React.FC<StoreShotProps> = ({ index, shot, line1, line2, tilt, badge }) => {
  const { width: W, height: H } = useVideoConfig();
  const pw = W * 0.66;
  const ph = (pw - pw * 0.096) * (2868 / 1320) + pw * 0.096;
  const phoneTop = 700;
  const cx = W / 2;
  const cy = phoneTop + ph / 2;
  const src = staticFile(`hires/${shot}.jpg`);
  return (
    <AbsoluteFill>
      <Panorama index={index} />
      {/* Light rays behind the phone */}
      <div
        style={{
          position: "absolute",
          left: cx - H * 0.6,
          top: cy - H * 0.6,
          width: H * 1.2,
          height: H * 1.2,
          borderRadius: "50%",
          background:
            "repeating-conic-gradient(from 0deg, rgba(255,220,120,0.16) 0deg 6deg, transparent 6deg 18deg)",
          maskImage: "radial-gradient(circle, black 10%, transparent 55%)",
          WebkitMaskImage: "radial-gradient(circle, black 10%, transparent 55%)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: cx - pw * 0.9,
          top: cy - pw * 0.9,
          width: pw * 1.8,
          height: pw * 1.8,
          borderRadius: "50%",
          background: "radial-gradient(circle, rgba(56,225,255,0.45) 0%, rgba(56,225,255,0.12) 40%, transparent 68%)",
        }}
      />
      {/* Floor glow under the phone */}
      <div
        style={{
          position: "absolute",
          left: cx - pw * 0.7,
          top: phoneTop + ph - 40,
          width: pw * 1.4,
          height: 150,
          borderRadius: "50%",
          background: "radial-gradient(ellipse, rgba(56,225,255,0.75) 0%, rgba(56,225,255,0.2) 45%, transparent 70%)",
        }}
      />
      <div
        style={{
          position: "absolute",
          top: 140,
          width: W,
          textAlign: "center",
          fontFamily: FONT,
          fontWeight: 700,
          lineHeight: 1.04,
        }}
      >
        <div style={{ fontSize: 112, color: INK, textShadow: "0 0 30px rgba(56,225,255,0.6), 0 6px 0 rgba(0,0,0,0.5)" }}>
          {line1}
        </div>
        <div style={{ fontSize: 168, color: GOLD, textShadow: "0 0 40px rgba(255,190,40,0.85), 0 9px 0 #7A3A00" }}>
          {line2}
        </div>
      </div>
      <Phone width={pw} style={{ left: (W - pw) / 2, top: phoneTop, rotate: `${tilt}deg` }}>
        <Img src={src} style={{ width: "100%", height: "100%", objectFit: "cover" }} />
      </Phone>
      {BALL_SETS[index % BALL_SETS.length].map((b, i) => (
        <Ball key={i} x={b.x * W} y={b.y * H} d={b.d} color={b.c} blur={b.blur} />
      ))}
      {badge ? (
        <div
          style={{
            position: "absolute",
            top: phoneTop + 60,
            right: 40,
            padding: "20px 44px",
            borderRadius: 60,
            background: "linear-gradient(135deg,#FFE27A,#FFB020)",
            color: "#3A1A00",
            fontFamily: FONT,
            fontWeight: 700,
            fontSize: 66,
            rotate: "8deg",
            boxShadow: "0 0 50px rgba(255,190,40,0.8), 0 16px 30px rgba(0,0,0,0.5)",
          }}
        >
          {badge}
        </div>
      ) : null}
    </AbsoluteFill>
  );
};

export const STORE_SHOTS: Omit<StoreShotProps, "index">[] = [
  {
    shot: "unlock-15",
    line1: "İBRE TOPA GELİNCE",
    line2: "DOKUN!",
    tilt: -3,
  },
  { shot: "unlock-08", line1: "TOPLARI PATLAT,", line2: "KİLİDİ AÇ!", tilt: 3, badge: "x5 KOMBO" },
  { shot: "06-specials", line1: "ALTIN · BUZ · BOMBA", line2: "ÖZEL TOPLAR", tilt: -3 },
  { shot: "08-boss", line1: "DÖNEN ÇEMBERLİ", line2: "BOSS KİLİTLER", tilt: 3 },
  { shot: "09-theme", line1: "HER 10 LEVELDE", line2: "YENİ KASA", tilt: -3 },
  { shot: "03-daily-menu", line1: "HER GÜN YENİ", line2: "GÜNLÜK KİLİT", tilt: 3, badge: "SERİNİ KORU" },
  { shot: "17-leaderboard", line1: "DÜNYAYLA YARIŞ", line2: "ZİRVEYE ÇIK", tilt: -3 },
];
