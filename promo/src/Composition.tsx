import { Composition, Folder, Still } from "remotion";
import { Promo, PROMO_FRAMES } from "./Promo";
import { STORE_H, STORE_SHOTS, STORE_W, StoreShot } from "./StoreShots";
import "./parts";

// 1080 x 2340 has the App Preview aspect (886 x 1920); scaled down after rendering.
export const MyComposition = () => {
  return (
    <>
      <Composition
        id="PromoTR"
        component={Promo}
        durationInFrames={PROMO_FRAMES}
        fps={30}
        width={1080}
        height={2340}
      />
      <Folder name="Store">
        {STORE_SHOTS.map((s, i) => (
          <Still
            key={s.shot}
            id={`Store-TR-${i + 1}`}
            component={StoreShot}
            width={STORE_W}
            height={STORE_H}
            defaultProps={{ ...s, index: i }}
          />
        ))}
      </Folder>
    </>
  );
};
