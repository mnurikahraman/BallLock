import { Composition } from "remotion";
import { Promo, PROMO_FRAMES } from "./Promo";
import "./parts";

// 1080 x 2340 has the App Preview aspect (886 x 1920); scaled down after rendering.
export const MyComposition = () => {
  return (
    <Composition
      id="PromoTR"
      component={Promo}
      durationInFrames={PROMO_FRAMES}
      fps={30}
      width={1080}
      height={2340}
    />
  );
};
