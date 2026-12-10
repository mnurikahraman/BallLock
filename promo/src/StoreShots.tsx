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

export const StoreShot: React.FC<StoreShotProps> = ({ index, shot, line1, line2, tilt, zoom, badge }) => {
  const { width: W } = useVideoConfig();
  const pw = W * 0.8;
  const ph = pw * (2868 / 1320) + pw * 0.06;
  const phoneTop = 760;
  const src = staticFile(`hires/${shot}.jpg`);
  // Screen area inside the phone frame (bezel 3% + inner 1.8%).
  const inset = pw * 0.03 + pw * 0.018;
  const screenW = pw - inset * 2;
  const screenH = ph - inset * 2;
  const zd = zoom ? zoom.d * screenW * 1.35 : 0;
  return (
    <AbsoluteFill>
      <Panorama index={index} />
      <div
        style={{
          position: "absolute",
          top: 150,
          width: W,
          textAlign: "center",
          fontFamily: FONT,
          fontWeight: 700,
          lineHeight: 1.04,
        }}
      >
        <div style={{ fontSize: 120, color: INK, textShadow: "0 0 30px rgba(56,225,255,0.6), 0 6px 0 rgba(0,0,0,0.5)" }}>
          {line1}
        </div>
        <div
          style={{
            fontSize: 176,
            color: GOLD,
            textShadow: "0 0 40px rgba(255,190,40,0.85), 0 9px 0 #7A3A00",
          }}
        >
          {line2}
        </div>
      </div>
      <Phone
        width={pw}
        style={{
          left: (W - pw) / 2,
          top: phoneTop,
          rotate: `${tilt}deg`,
        }}
      >
        <Img src={src} style={{ width: "100%", height: "100%", objectFit: "cover" }} />
      </Phone>
      {zoom ? (
        <div
          style={{
            position: "absolute",
            width: zd,
            height: zd,
            top: phoneTop + inset + zoom.y * screenH - zd / 2 + 40,
            left: zoom.side === "left" ? -zd * 0.12 : W - zd * 0.88,
            borderRadius: "50%",
            overflow: "hidden",
            border: `10px solid ${GOLD}`,
            boxShadow: "0 0 80px rgba(255,190,40,0.8), 0 40px 80px rgba(0,0,0,0.6)",
          }}
        >
          <Img
            src={src}
            style={{
              position: "absolute",
              width: 1320 * (zd / (zoom.d * 1320)),
              left: zd / 2 - zoom.x * 1320 * (zd / (zoom.d * 1320)),
              top: zd / 2 - zoom.y * 2868 * (zd / (zoom.d * 1320)),
            }}
          />
        </div>
      ) : null}
      {badge ? (
        <div
          style={{
            position: "absolute",
            top: phoneTop + 120,
            right: 50,
            padding: "18px 40px",
            borderRadius: 60,
            background: "linear-gradient(135deg,#FFE27A,#FFB020)",
            color: "#3A1A00",
            fontFamily: FONT,
            fontWeight: 700,
            fontSize: 64,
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
