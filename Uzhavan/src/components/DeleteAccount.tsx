import { useState } from "react";
import { Linking, Modal, Pressable, StyleSheet, Text, TextInput, View } from "react-native";
import { BlockedPeople } from "./Safety";
import { useAuth } from "../context/AuthContext";
import { API_BASE_URL, api } from "../lib/api";

export function DeleteAccount() {
  const { signOut } = useAuth();
  const [open, setOpen] = useState(false);
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const close = () => {
    setOpen(false);
    setPassword("");
    setError("");
  };

  const remove = async () => {
    setBusy(true);
    setError("");
    try {
      await api("/me/delete", { method: "POST", body: { password } });
      close();
      await signOut();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not delete the account");
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <BlockedPeople />
      <Pressable
        style={styles.link}
        onPress={() => void Linking.openURL(`${API_BASE_URL}/privacy`)}
        accessibilityRole="link"
      >
        <Text style={styles.cancel}>Privacy policy</Text>
      </Pressable>
      <Pressable style={styles.link} onPress={() => setOpen(true)} accessibilityRole="button">
        <Text style={styles.linkText}>Delete account</Text>
      </Pressable>
      <Modal visible={open} transparent animationType="fade" onRequestClose={close}>
        <View style={styles.backdrop}>
          <View style={styles.card}>
            <Text style={styles.title}>Delete your account?</Text>
            <Text style={styles.body}>
              This erases your personal details and documents and cannot be undone. Past order and payment records are
              kept without your identity.
            </Text>
            <TextInput
              style={styles.input}
              value={password}
              onChangeText={setPassword}
              placeholder="Enter your password"
              placeholderTextColor="#6b726d"
              secureTextEntry
              autoCapitalize="none"
            />
            {error ? <Text style={styles.error}>{error}</Text> : null}
            <Pressable
              style={[styles.danger, (busy || !password) && styles.off]}
              disabled={busy || !password}
              onPress={() => void remove()}
            >
              <Text style={styles.dangerText}>{busy ? "Deleting..." : "Delete permanently"}</Text>
            </Pressable>
            <Pressable style={styles.link} onPress={close} disabled={busy}>
              <Text style={styles.cancel}>Cancel</Text>
            </Pressable>
          </View>
        </View>
      </Modal>
    </>
  );
}

const styles = StyleSheet.create({
  link: { alignItems: "center", paddingVertical: 14 },
  linkText: { color: "#b3261e", textDecorationLine: "underline", fontSize: 14 },
  backdrop: { flex: 1, justifyContent: "center", padding: 24, backgroundColor: "rgba(0,0,0,0.5)" },
  card: { backgroundColor: "#fff", borderRadius: 16, padding: 20, gap: 12 },
  title: { fontSize: 18, fontWeight: "700", color: "#1b1f1c" },
  body: { fontSize: 14, lineHeight: 20, color: "#444b46" },
  input: { borderWidth: 1, borderColor: "#cfd6d1", borderRadius: 10, padding: 12, color: "#1b1f1c" },
  error: { color: "#b3261e" },
  danger: { backgroundColor: "#b3261e", borderRadius: 10, padding: 14, alignItems: "center" },
  off: { opacity: 0.5 },
  dangerText: { color: "#fff", fontWeight: "700" },
  cancel: { color: "#444b46" },
});
