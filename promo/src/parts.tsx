import { loadFont } from "@remotion/fonts";
import React from "react";
import {
  AbsoluteFill,
  Easing,
  interpolate,
  random,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";

export const FONT = "Oswald";

export const fontsLoaded = Promise.all([
  loadFont({ family: FONT, url: staticFile("Oswald-Bold.ttf"), weight: "700" }),
  loadFont({ family: FONT, url: staticFile("Oswald-SemiBold.ttf"), weight: "600" }),
]);

export const GOLD = "#FFD23F";
export const CYAN = "#38E1FF";
export const INK = "#F2F6FF";

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

/** Night-blue vault backdrop: drifting glow blobs, diagonal neon lines and floating sparks. */
export const NeonBackground: React.FC<{ hue?: string }> = ({ hue = "#1D47B8" }) => {
  const frame = useCurrentFrame();
  const { width, height } = useVideoConfig();
  const sparks = new Array(36).fill(0).map((_, i) => {
    const x = random(`x${i}`) * width;
    const speed = 0.6 + random(`s${i}`) * 1.8;
    const y = (random(`y${i}`) * height - frame * speed * 3 + height * 4) % (height + 40);
    const size = 2 + random(`r${i}`) * 5;
    const tw = 0.35 + 0.65 * Math.abs(Math.sin(frame / 12 + i));
    return (
      <div
        key={i}
        style={{
          position: "absolute",
          left: x,
          top: y,
          width: size,
          height: size,
          borderRadius: size,
          background: i % 3 === 0 ? GOLD : CYAN,
          opacity: tw * 0.8,
          boxShadow: `0 0 ${size * 3}px ${i % 3 === 0 ? GOLD : CYAN}`,
        }}
      />
    );
  });
  return (
    <AbsoluteFill style={{ background: "#050A1E", overflow: "hidden" }}>
      <div
        style={{
          position: "absolute",
          width: width * 1.4,
          height: width * 1.4,
          left: -width * 0.2 + Math.sin(frame / 40) * 80,
          top: -width * 0.55 + Math.cos(frame / 50) * 60,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${hue} 0%, transparent 65%)`,
          opacity: 0.9,
        }}
      />
      <div
        style={{
          position: "absolute",
          width: width * 1.3,
          height: width * 1.3,
          left: width * 0.1 + Math.cos(frame / 45) * 90,
          top: height - width * 0.7 + Math.sin(frame / 35) * 60,
          borderRadius: "50%",
          background: "radial-gradient(circle, #0E6E9A 0%, transparent 65%)",
          opacity: 0.75,
        }}
      />
      <AbsoluteFill
        style={{
          backgroundImage:
            "repeating-linear-gradient(135deg, rgba(56,225,255,0.07) 0 2px, transparent 2px 90px), repeating-linear-gradient(45deg, rgba(255,80,80,0.05) 0 2px, transparent 2px 130px)",
          backgroundPosition: `${frame * 1.5}px 0, ${-frame}px 0`,
        }}
      />
      {sparks}
    </AbsoluteFill>
  );
};

/** iPhone-style frame (titanium rim, black bezel, Dynamic Island) around `children`. */
export const Phone: React.FC<{
  width: number;
  children: React.ReactNode;
  style?: React.CSSProperties;
}> = ({ width, children, style }) => {
  const bezel = width * 0.03;
  // Frame height follows the screen's own aspect so screenshots are not cropped.
  const inner = bezel * 1.6;
  const h = (width - inner * 2) * (2868 / 1320) + inner * 2;
  const radius = width * 0.14;
  return (
    <div
      style={{
        position: "absolute",
        width,
        height: h,
        borderRadius: radius,
        padding: bezel,
        background: "linear-gradient(145deg,#C9D3E6,#5D6A82 30%,#2A3346 60%,#A9B6CE)",
        boxShadow:
          "0 60px 120px rgba(0,0,0,0.6), 0 0 80px rgba(56,225,255,0.35), inset 0 0 6px rgba(255,255,255,0.6)",
        ...style,
      }}
    >
      <div
        style={{
          position: "relative",
          width: "100%",
          height: "100%",
          borderRadius: radius - bezel,
          background: "#000",
          padding: bezel * 0.6,
        }}
      >
        <div
          style={{
            position: "relative",
            width: "100%",
            height: "100%",
            borderRadius: radius - bezel * 1.6,
            overflow: "hidden",
            background: "#000",
          }}
        >
          {children}
          <div
            style={{
              position: "absolute",
              top: width * 0.03,
              left: "50%",
              width: width * 0.3,
              height: width * 0.085,
              translate: "-50% 0",
              borderRadius: width,
              background: "#000",
            }}
          />
        </div>
      </div>
    </div>
  );
};

/** Big headline whose words pop in one after another; optional gold second line. */
export const PopTitle: React.FC<{
  line1: string;
  line2?: string;
  top: number;
  size?: number;
  delay?: number;
  out?: number;
}> = ({ line1, line2, top, size = 112, delay = 0, out }) => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();
  const words1 = line1.split(" ");
  const fadeOut = out === undefined ? 1 : interpolate(frame, [out - 8, out], [1, 0], clamp);
  const word = (w: string, i: number, gold: boolean, base: number) => {
    const s = spring({ frame: frame - base - i * 4, fps, config: { damping: 11, stiffness: 180 } });
    return (
      <span
        key={`${w}${i}`}
        style={{
          display: "inline-block",
          marginRight: "0.25em",
          scale: String(interpolate(s, [0, 1], [0.3, 1])),
          opacity: s,
          translate: `0 ${interpolate(s, [0, 1], [60, 0])}px`,
          color: gold ? GOLD : INK,
          textShadow: gold
            ? "0 0 30px rgba(255,190,40,0.8), 0 6px 0 #7A3A00"
            : "0 0 24px rgba(56,225,255,0.55), 0 5px 0 rgba(0,0,0,0.5)",
        }}
      >
        {w}
      </span>
    );
  };
  return (
    <div
      style={{
        position: "absolute",
        top,
        left: 60,
        width: width - 120,
        textAlign: "center",
        fontFamily: FONT,
        fontWeight: 700,
        fontSize: size,
        lineHeight: 1.05,
        letterSpacing: 1,
        opacity: fadeOut,
      }}
    >
      <div>{words1.map((w, i) => word(w, i, false, delay))}</div>
      {line2 ? (
        <div style={{ fontSize: size * 1.35 }}>
          {line2.split(" ").map((w, i) => word(w, i, true, delay + words1.length * 4 + 4))}
        </div>
      ) : null}
    </div>
  );
};

/** White flash that peaks at `at` (frames) and fades quickly. */
export const Flash: React.FC<{ at: number; strength?: number }> = ({ at, strength = 0.85 }) => {
  const frame = useCurrentFrame();
  return (
    <AbsoluteFill
      style={{
        background: "radial-gradient(circle, #FFF6C8 0%, rgba(255,210,63,0.6) 40%, transparent 75%)",
        opacity: interpolate(frame, [at - 2, at, at + 14], [0, strength, 0], {
          ...clamp,
          easing: Easing.out(Easing.quad),
        }),
        pointerEvents: "none",
      }}
    />
  );
};
