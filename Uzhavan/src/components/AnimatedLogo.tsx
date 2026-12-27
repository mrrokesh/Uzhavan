import { useEffect, useRef } from "react";
import { Animated, Easing, StyleSheet, View, type ViewStyle } from "react-native";

type Transform = NonNullable<Extract<ViewStyle["transform"], readonly unknown[]>>[number];
import { APP_NAME, IS_BUYER_APP } from "../lib/appInfo";
import { colors } from "../theme";
import { LogoMark, type SproutPart } from "./Logo";

/**
 * The sprout growing: the ground settles, the stem rises, the two leaves
 * unfurl one after the other, then the name fades in. Afterwards it sways
 * gently for as long as it stays on screen, so a slow start still looks alive.
 *
 * Every part is its own layer so it can scale around its own pivot. Pivots are
 * in the drawing's units (the viewBox in Logo.tsx starts at 14,10 and is 72x84)
 * and match the shapes drawn there.
 */
const BOX_W = 72;
const BOX_H = 84;
const ORIGIN_X = 14;
const ORIGIN_Y = 10;

const DY = IS_BUYER_APP ? -6 : 0;
const PIVOT: Record<SproutPart | "all", { x: number; y: number }> = {
  base: { x: 50, y: IS_BUYER_APP ? 66 : 82 },
  stem: { x: 50, y: 82 + DY },
  left: { x: 50, y: 60 + DY },
  right: { x: 50, y: 50 + DY },
  all: { x: 50, y: 84 },
};

export function AnimatedLogo({
  size = 120,
  onDone,
  showName = true,
}: {
  size?: number;
  onDone?: () => void;
  showName?: boolean;
}) {
  const base = useRef(new Animated.Value(0)).current;
  const stem = useRef(new Animated.Value(0)).current;
  const left = useRef(new Animated.Value(0)).current;
  const right = useRef(new Animated.Value(0)).current;
  const name = useRef(new Animated.Value(0)).current;
  const sway = useRef(new Animated.Value(0)).current;
  const onDoneRef = useRef(onDone);
  onDoneRef.current = onDone;

  useEffect(() => {
    const grow = (v: Animated.Value) =>
      Animated.spring(v, { toValue: 1, friction: 6, tension: 90, useNativeDriver: true });
    const ease = (v: Animated.Value, toValue: number, duration: number) =>
      Animated.timing(v, { toValue, duration, easing: Easing.inOut(Easing.sin), useNativeDriver: true });

    const swayLoop = Animated.loop(Animated.sequence([ease(sway, 1, 1300), ease(sway, -1, 2600), ease(sway, 0, 1300)]));

    const intro = Animated.sequence([
      Animated.timing(base, { toValue: 1, duration: 260, easing: Easing.out(Easing.cubic), useNativeDriver: true }),
      Animated.timing(stem, { toValue: 1, duration: 320, easing: Easing.out(Easing.cubic), useNativeDriver: true }),
      Animated.stagger(140, [grow(left), grow(right)]),
      Animated.timing(name, { toValue: 1, duration: 280, useNativeDriver: true }),
    ]);

    intro.start(({ finished }) => {
      if (!finished) return;
      swayLoop.start();
      onDoneRef.current?.();
    });
    return () => {
      intro.stop();
      swayLoop.stop();
    };
  }, [base, stem, left, right, name, sway]);

  const unit = size / BOX_H; // pixels per drawing unit
  const width = BOX_W * unit;

  /** Transforms that act around `part`'s pivot instead of the layer's centre. */
  const around = (part: SproutPart | "all", transforms: Transform[]): Transform[] => {
    const px = (PIVOT[part].x - ORIGIN_X) * unit - width / 2;
    const py = (PIVOT[part].y - ORIGIN_Y) * unit - size / 2;
    return [{ translateX: px }, { translateY: py }, ...transforms, { translateX: -px }, { translateY: -py }];
  };

  const deg = (v: Animated.Value, from: string) => v.interpolate({ inputRange: [0, 1], outputRange: [from, "0deg"] });
  const layer = (part: SproutPart, style: Animated.WithAnimatedObject<ViewStyle>) => (
    <Animated.View key={part} style={[styles.layer, { width, height: size }, style]} pointerEvents="none">
      <LogoMark size={size} part={part} color={colors.forest} />
    </Animated.View>
  );

  return (
    <View style={styles.center}>
      <Animated.View
        style={{
          width,
          height: size,
          transform: around("all", [
            { rotate: sway.interpolate({ inputRange: [-1, 0, 1], outputRange: ["-3deg", "0deg", "3deg"] }) },
          ]),
        }}
      >
        {layer("base", {
          opacity: base,
          transform: around("base", [{ scaleX: base.interpolate({ inputRange: [0, 1], outputRange: [0.4, 1] }) }]),
        })}
        {layer("stem", { opacity: stem, transform: around("stem", [{ scaleY: stem }]) })}
        {layer("left", {
          opacity: left,
          transform: around("left", [{ scale: left }, { rotate: deg(left, "-25deg") }]),
        })}
        {layer("right", {
          opacity: right,
          transform: around("right", [{ scale: right }, { rotate: deg(right, "25deg") }]),
        })}
      </Animated.View>
      {showName ? (
        <Animated.Text
          style={[
            styles.name,
            { opacity: name, transform: [{ translateY: name.interpolate({ inputRange: [0, 1], outputRange: [8, 0] }) }] },
          ]}
        >
          {APP_NAME}
        </Animated.Text>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  center: { alignItems: "center", justifyContent: "center" },
  layer: { position: "absolute", left: 0, top: 0 },
  name: { marginTop: 20, fontSize: 26, fontWeight: "700", color: colors.forest, letterSpacing: -0.4 },
});
