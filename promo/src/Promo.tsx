import { Audio, Video } from "@remotion/media";
import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { CYAN, Flash, FONT, GOLD, INK, NeonBackground, Phone, PopTitle } from "./parts";

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

// Source footage: 1080 x 2346 (simulator recording scaled to 1080 wide). Dial centre ≈ (50%, 56%).
const SRC_W = 1080;
const SRC_H = 2346;
const DIAL_Y = 0.56;
const DIAL_D = 0.84 * SRC_W;

/** Round window onto the dial of the gameplay recording. */
const DialWindow: React.FC<{ size: number; zoom: number; trim: number }> = ({ size, zoom, trim }) => {
  const s = (size / DIAL_D) * zoom;
  return (
    <div
      style={{
        position: "absolute",
        inset: 0,
        borderRadius: "50%",
        overflow: "hidden",
      }}
    >
      <Video
        src={staticFile("gameplay.mp4")}
        trimBefore={trim}
        muted
        style={{
          position: "absolute",
          width: SRC_W * s,
          height: SRC_H * s,
          left: size / 2 - (SRC_W / 2) * s,
          top: size / 2 - SRC_H * DIAL_Y * s,
        }}
      />
    </div>
  );
};

// ---------- Scene 1: hook (4 s) ----------
const Hook: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();
  const size = width * 0.94;
  const pop = spring({ frame: frame - 6, fps, config: { damping: 12, stiffness: 120 } });
  return (
    <AbsoluteFill>
      <NeonBackground />
      <div
        style={{
          position: "absolute",
          width: size,
          height: size,
          left: (width - size) / 2,
          top: 680,
          scale: String(interpolate(pop, [0, 1], [0.2, 1]) * interpolate(frame, [0, 120], [1, 1.08])),
          rotate: `${interpolate(pop, [0, 1], [-40, 0])}deg`,
          borderRadius: "50%",
          boxShadow: `0 0 0 10px rgba(56,225,255,0.5), 0 0 120px ${CYAN}, 0 0 220px rgba(255,210,63,0.35)`,
        }}
      >
        <DialWindow size={size} zoom={0.9} trim={1 * fps} />
      </div>
      <PopTitle line1="TEK DOKUNUŞLA" line2="KASAYI AÇ!" top={180} size={104} delay={10} out={120} />
      <PopTitle line1="Zamanla · Dokun · Kilidi aç" top={1820} size={64} delay={40} out={120} />
    </AbsoluteFill>
  );
};

// ---------- Scene 2: gameplay in a tilted phone (8 s) ----------
const PhoneGameplay: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const pw = width * 0.7;
  const rise = spring({ frame, fps, config: { damping: 14, stiffness: 90 } });
  return (
    <AbsoluteFill>
      <NeonBackground />
      <AbsoluteFill style={{ perspective: 2200 }}>
        <Phone
          width={pw}
          style={{
            left: (width - pw) / 2,
            top: 520,
            translate: `0 ${interpolate(rise, [0, 1], [height, 0]) + Math.sin(frame / 22) * 14}px`,
            rotate: `${interpolate(frame, [0, 240], [-4, 3])}deg`,
            transform: `rotateY(${interpolate(frame, [0, 240], [-16, 12])}deg) rotateX(8deg)`,
          }}
        >
          <Video src={staticFile("gameplay.mp4")} muted style={{ width: "100%", height: "100%", objectFit: "cover" }} />
        </Phone>
      </AbsoluteFill>
      <Sequence durationInFrames={118} name="Title: tap">
        <PopTitle line1="İBRE TOPA GELİNCE" line2="DOKUN!" top={140} size={96} delay={4} out={118} />
      </Sequence>
      <Sequence from={118} name="Title: pop">
        <PopTitle line1="TOPLARI PATLAT," line2="KİLİDİ AÇ!" top={140} size={96} />
      </Sequence>
      <Flash at={212} strength={0.55} />
    </AbsoluteFill>
  );
};

// ---------- Scene 3: unlock close-up (3 s) ----------
const UnlockCloseUp: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();
  const size = width * 0.98;
  const hit = 58;
  const shake = frame > hit && frame < hit + 12 ? Math.sin(frame * 3.1) * (hit + 12 - frame) * 2.2 : 0;
  return (
    <AbsoluteFill>
      <NeonBackground hue="#6A2BB8" />
      <div
        style={{
          position: "absolute",
          width: size,
          height: size,
          left: (width - size) / 2 + shake,
          top: 700 + shake * 0.6,
          scale: String(interpolate(frame, [0, 90], [0.92, 1.06])),
          borderRadius: "50%",
          boxShadow: `0 0 160px rgba(255,210,63,${interpolate(frame, [hit - 2, hit + 4, hit + 40], [0.2, 0.9, 0.35], clamp)})`,
        }}
      >
        <DialWindow size={size} zoom={0.9} trim={15.6 * fps} />
      </div>
      <PopTitle line1="MÜKEMMEL VURUŞ," line2="KOMBOYU KATLA!" top={140} size={92} delay={0} />
      <Flash at={hit} />
    </AbsoluteFill>
  );
};

// ---------- Scene 4: feature carousel (5 x 2 s) ----------
const FEATURES = [
  { shot: "06-specials", title: "ÖZEL TOPLAR", sub: "Altın · Buz · Çift · Bomba", hue: "#B8541D" },
  { shot: "08-boss", title: "BOSS KİLİTLERİ", sub: "Dönen çembere meydan oku", hue: "#0F7A55" },
  { shot: "09-theme", title: "YENİ KASALAR", sub: "Her 10 levelde bir tema", hue: "#6A2BB8" },
  { shot: "03-daily-menu", title: "GÜNLÜK KİLİT", sub: "Her gün yeni, serini koru", hue: "#1D47B8" },
  { shot: "17-leaderboard", title: "LİDER TABLOSU", sub: "Dünyayla yarış", hue: "#A8861A" },
] as const;

const FeatureCard: React.FC<{ shot: string; title: string; sub: string; hue: string; length: number }> = ({
  shot,
  title,
  sub,
  hue,
  length,
}) => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();
  const pw = width * 0.62;
  const enter = spring({ frame: frame + 5, fps, config: { damping: 15, stiffness: 140 } });
  const exit = interpolate(frame, [length - 6, length], [0, 1], clamp);
  const x = interpolate(enter, [0, 1], [width, 0]) - exit * width * 1.1;
  const subIn = spring({ frame: frame - 8, fps, config: { damping: 16 } });
  return (
    <AbsoluteFill>
      <NeonBackground hue={hue} />
      <AbsoluteFill style={{ perspective: 2000 }}>
        <Phone
          width={pw}
          style={{
            left: (width - pw) / 2,
            top: 600,
            translate: `${x}px 0`,
            transform: `rotateY(${interpolate(enter, [0, 1], [-50, -10]) + exit * -30 + frame * 0.25}deg) rotateZ(${interpolate(enter, [0, 1], [8, 2])}deg)`,
          }}
        >
          <Img src={staticFile(`shots/${shot}.jpg`)} style={{ width: "100%", height: "100%", objectFit: "cover" }} />
        </Phone>
      </AbsoluteFill>
      <div
        style={{
          position: "absolute",
          top: 170,
          width,
          textAlign: "center",
          fontFamily: FONT,
          fontWeight: 700,
          fontSize: 124,
          color: GOLD,
          scale: String(interpolate(enter, [0, 1], [1.6, 1])),
          opacity: enter * (1 - exit),
          textShadow: "0 0 34px rgba(255,190,40,0.8), 0 7px 0 #7A3A00",
        }}
      >
        {title}
      </div>
      <div
        style={{
          position: "absolute",
          top: 345,
          width,
          textAlign: "center",
          fontFamily: FONT,
          fontWeight: 600,
          fontSize: 58,
          color: INK,
          opacity: subIn * (1 - exit),
          translate: `0 ${interpolate(subIn, [0, 1], [30, 0])}px`,
          textShadow: "0 0 20px rgba(56,225,255,0.6)",
        }}
      >
        {sub}
      </div>
    </AbsoluteFill>
  );
};

// ---------- Scene 5: end card (4 s) ----------
const EndCard: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, width } = useVideoConfig();
  const icon = spring({ frame: frame - 4, fps, config: { damping: 10, stiffness: 120 } });
  const name = spring({ frame: frame - 14, fps, config: { damping: 13 } });
  const tag = spring({ frame: frame - 26, fps, config: { damping: 16 } });
  const fan = spring({ frame, fps, config: { damping: 18, stiffness: 80 } });
  const pw = width * 0.5;
  const phones = [
    { shot: "08-boss", angle: -16, dx: -0.3 },
    { shot: "09-theme", angle: 16, dx: 0.3 },
    { shot: "02-menu", angle: 0, dx: 0 },
  ];
  return (
    <AbsoluteFill>
      <NeonBackground />
      {phones.map((p) => (
        <Phone
          key={p.shot}
          width={pw}
          style={{
            left: (width - pw) / 2 + p.dx * width * fan,
            top: 940 + Math.abs(p.dx) * 120,
            rotate: `${p.angle * fan}deg`,
            opacity: 0.55 + (p.dx === 0 ? 0.45 : 0),
            scale: String(0.8 + 0.2 * fan),
          }}
        >
          <Img src={staticFile(`shots/${p.shot}.jpg`)} style={{ width: "100%", height: "100%", objectFit: "cover" }} />
        </Phone>
      ))}
      <AbsoluteFill style={{ background: "linear-gradient(#050A1EEE 0%, #050A1EAA 45%, transparent 70%)" }} />
      <Img
        src={staticFile("icon.png")}
        style={{
          position: "absolute",
          width: 300,
          height: 300,
          left: (width - 300) / 2,
          top: 190,
          borderRadius: 68,
          scale: String(interpolate(icon, [0, 1], [0.2, 1])),
          rotate: `${interpolate(icon, [0, 1], [-30, 0])}deg`,
          boxShadow: "0 0 90px rgba(56,225,255,0.7), 0 30px 60px rgba(0,0,0,0.6)",
        }}
      />
      <div
        style={{
          position: "absolute",
          top: 520,
          width,
          textAlign: "center",
          fontFamily: FONT,
          fontWeight: 700,
          fontSize: 170,
          letterSpacing: 6,
          opacity: name,
          scale: String(interpolate(name, [0, 1], [1.4, 1])),
        }}
      >
        <span style={{ color: INK, textShadow: "0 0 30px rgba(56,225,255,0.8)" }}>BALL </span>
        <span style={{ color: GOLD, textShadow: "0 0 34px rgba(255,190,40,0.9), 0 7px 0 #7A3A00" }}>LOCK</span>
      </div>
      <div
        style={{
          position: "absolute",
          top: 745,
          width,
          textAlign: "center",
          fontFamily: FONT,
          fontWeight: 600,
          fontSize: 62,
          color: INK,
          opacity: tag,
          translate: `0 ${interpolate(tag, [0, 1], [30, 0])}px`,
        }}
      >
        Zamanla. Dokun. Kilidi aç.
      </div>
    </AbsoluteFill>
  );
};

export const PROMO_FRAMES = 870;

export const Promo: React.FC = () => {
  const { fps } = useVideoConfig();
  const feature = 2 * fps;
  return (
    <AbsoluteFill style={{ background: "#050A1E" }}>
      <Sequence name="Hook" durationInFrames={4 * fps}>
        <Hook />
      </Sequence>
      <Sequence name="Gameplay" from={4 * fps} durationInFrames={8 * fps}>
        <PhoneGameplay />
      </Sequence>
      <Sequence name="Unlock" from={12 * fps} durationInFrames={3 * fps}>
        <UnlockCloseUp />
      </Sequence>
      {FEATURES.map((f, i) => (
        <Sequence key={f.shot} name={f.title} from={15 * fps + i * feature} durationInFrames={feature}>
          <FeatureCard {...f} length={feature} />
        </Sequence>
      ))}
      <Sequence name="End card" from={25 * fps} durationInFrames={4 * fps}>
        <EndCard />
      </Sequence>
      <Audio src={staticFile("music.wav")} />
      {FEATURES.map((f, i) => (
        <Sequence key={`w${f.shot}`} from={15 * fps + i * feature - 3} durationInFrames={fps}>
          <Audio src={staticFile("sfx-whoosh.wav")} volume={0.5} />
        </Sequence>
      ))}
      <Sequence from={4 * fps + 210} durationInFrames={2 * fps}>
        <Audio src={staticFile("sfx-ding.wav")} volume={0.35} />
      </Sequence>
      <Sequence from={12 * fps + 56} durationInFrames={2 * fps}>
        <Audio src={staticFile("sfx-ding.wav")} volume={0.45} />
      </Sequence>
      <Sequence from={25 * fps - 2} durationInFrames={fps}>
        <Audio src={staticFile("sfx-whip.wav")} volume={0.5} />
      </Sequence>
    </AbsoluteFill>
  );
};
