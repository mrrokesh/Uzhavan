import { StyleSheet, Text, View } from "react-native";
import Svg, { Path, Rect } from "react-native-svg";
import { Ionicons } from "@expo/vector-icons";
import { APP_NAME, IS_BUYER_APP } from "../lib/appInfo";
import { colors } from "../theme";

/**
 * A sprout — two leaves on a stem. The seller app plants it in the ground; the
 * buyer app sets it in a basket. Drawn in a 100-unit box so it stays crisp at
 * any size, and the same shapes as the launcher icon.
 */
export type SproutPart = "stem" | "left" | "right" | "base";

/** Draws the whole sprout, or just one `part` of it so each can be animated on its own. */
export function LogoMark({
  size = 28,
  color = colors.forest,
  part,
}: {
  size?: number;
  color?: string;
  part?: SproutPart;
}) {
  const dy = IS_BUYER_APP ? -6 : 0;
  const show = (p: SproutPart) => !part || part === p;
  return (
    <Svg width={size} height={size} viewBox="14 10 72 84">
      {show("stem") ? <Rect x={47.5} y={50 + dy} width={5} height={32} fill={color} /> : null}
      {show("left") ? (
        <Path d={`M50 ${60 + dy} C30 ${62 + dy} 19 ${49 + dy} 19 ${33 + dy} C37 ${33 + dy} 50 ${42 + dy} 50 ${60 + dy} Z`} fill={color} />
      ) : null}
      {show("right") ? (
        <Path d={`M50 ${50 + dy} C50 ${30 + dy} 62 ${17 + dy} 82 ${17 + dy} C82 ${37 + dy} 69 ${50 + dy} 50 ${50 + dy} Z`} fill={color} />
      ) : null}
      {show("base") ? (
        IS_BUYER_APP ? (
          <Path d="M22 66 H78 C78 82 66 91 50 91 C34 91 22 82 22 66 Z" fill={color} />
        ) : (
          <Rect x={24} y={80} width={52} height={5.5} rx={2.75} fill={color} />
        )
      ) : null}
    </Svg>
  );
}

/** The mark beside the app's name, which is whichever app this build is. */
export function Logo({ compact = false }: { compact?: boolean }) {
  return (
    <View style={styles.row}>
      <LogoMark size={compact ? 22 : 28} />
      <Text style={[styles.word, compact && { fontSize: 18 }]}>{APP_NAME}</Text>
    </View>
  );
}

export function SuccessMark() {
  return (
    <View style={styles.wrap}>
      <View style={styles.circle}>
        <Ionicons name="checkmark" size={36} color={colors.forest} />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: "row", alignItems: "center", gap: 8 },
  word: { fontSize: 20, fontWeight: "700", color: colors.forest, letterSpacing: -0.3 },
  wrap: { alignItems: "center", justifyContent: "center", height: 108 },
  circle: {
    width: 88,
    height: 88,
    borderRadius: 44,
    backgroundColor: colors.mint,
    alignItems: "center",
    justifyContent: "center",
  },
});
