import { useState } from "react";
import { Alert, Modal, Pressable, ScrollView, StyleSheet, Text, TextInput, View } from "react-native";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "../lib/api";

const REASONS = [
  ["SPAM", "Spam"],
  ["FRAUD", "Fraud or a fake listing"],
  ["ABUSE", "Abusive or threatening"],
  ["INAPPROPRIATE", "Inappropriate content"],
  ["OTHER", "Something else"],
] as const;

type Subject = { cropId: string } | { conversationId: string };

const message = (err: unknown) => (err instanceof Error ? err.message : "Check your connection and try again.");

/** "Report or block" link for a listing or a chat. */
export function SafetyActions({ subject, onBlocked }: { subject: Subject; onBlocked: () => void }) {
  const qc = useQueryClient();
  const [open, setOpen] = useState(false);
  const [reason, setReason] = useState<string>("");
  const [details, setDetails] = useState("");
  const [busy, setBusy] = useState(false);

  const close = () => {
    setOpen(false);
    setReason("");
    setDetails("");
  };

  const report = async () => {
    setBusy(true);
    try {
      await api("/reports", { method: "POST", body: { ...subject, reason, details: details.trim() || undefined } });
      close();
      Alert.alert("Report sent", "Our team will review it.");
    } catch (err) {
      Alert.alert("Couldn’t send the report", message(err));
    } finally {
      setBusy(false);
    }
  };

  const block = async () => {
    setBusy(true);
    try {
      await api("/blocks", { method: "POST", body: subject });
      close();
      await qc.invalidateQueries();
      onBlocked();
    } catch (err) {
      Alert.alert("Couldn’t block", message(err));
    } finally {
      setBusy(false);
    }
  };

  const confirmBlock = () =>
    Alert.alert(
      "Block this person?",
      "You won’t see each other’s messages or listings. You can unblock them from your profile.",
      [
        { text: "Cancel", style: "cancel" },
        { text: "Block", style: "destructive", onPress: () => void block() },
      ],
    );

  return (
    <>
      <Pressable style={styles.link} onPress={() => setOpen(true)} accessibilityRole="button">
        <Text style={styles.linkText}>Report or block</Text>
      </Pressable>
      <Modal visible={open} transparent animationType="fade" onRequestClose={close}>
        <View style={styles.backdrop}>
          <ScrollView style={styles.scroll} contentContainerStyle={styles.card} keyboardShouldPersistTaps="handled">
            <Text style={styles.title}>Report</Text>
            {REASONS.map(([value, label]) => (
              <Pressable
                key={value}
                style={[styles.option, reason === value && styles.picked]}
                onPress={() => setReason(value)}
                accessibilityRole="radio"
                accessibilityState={{ checked: reason === value }}
              >
                <Text style={styles.body}>{label}</Text>
              </Pressable>
            ))}
            <TextInput
              style={styles.input}
              value={details}
              onChangeText={setDetails}
              placeholder="What happened? (optional)"
              placeholderTextColor="#6b726d"
              maxLength={1000}
              multiline
            />
            <Pressable
              style={[styles.primary, (busy || !reason) && styles.off]}
              disabled={busy || !reason}
              onPress={() => void report()}
            >
              <Text style={styles.primaryText}>Send report</Text>
            </Pressable>
            <Pressable style={styles.link} onPress={confirmBlock} disabled={busy}>
              <Text style={styles.linkText}>Block this person</Text>
            </Pressable>
            <Pressable style={styles.link} onPress={close} disabled={busy}>
              <Text style={styles.cancel}>Cancel</Text>
            </Pressable>
          </ScrollView>
        </View>
      </Modal>
    </>
  );
}

/** Account-screen list of blocked people. Renders nothing when there are none. */
export function BlockedPeople() {
  const qc = useQueryClient();
  const blocks = useQuery({ queryKey: ["blocks"], queryFn: () => api<{ id: string; name: string }[]>("/blocks") });

  const unblock = async (id: string) => {
    try {
      await api(`/blocks/${id}`, { method: "DELETE" });
      await qc.invalidateQueries();
    } catch (err) {
      Alert.alert("Couldn’t unblock", message(err));
    }
  };

  if (!blocks.data?.length) return null;
  return (
    <View style={styles.blocked}>
      <Text style={styles.title}>Blocked</Text>
      {blocks.data.map((b) => (
        <View key={b.id} style={styles.row}>
          <Text style={styles.body}>{b.name}</Text>
          <Pressable onPress={() => void unblock(b.id)} hitSlop={10} accessibilityRole="button">
            <Text style={styles.unblock}>Unblock</Text>
          </Pressable>
        </View>
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  link: { alignItems: "center", paddingVertical: 12 },
  linkText: { color: "#b3261e", textDecorationLine: "underline", fontSize: 14 },
  backdrop: { flex: 1, justifyContent: "center", padding: 24, backgroundColor: "rgba(0,0,0,0.5)" },
  scroll: { flexGrow: 0, backgroundColor: "#fff", borderRadius: 16 },
  card: { padding: 20, gap: 10 },
  title: { fontSize: 18, fontWeight: "700", color: "#1b1f1c" },
  body: { fontSize: 14, color: "#1b1f1c" },
  option: { borderWidth: 1, borderColor: "#cfd6d1", borderRadius: 10, padding: 12 },
  picked: { borderColor: "#1f6b3a", backgroundColor: "#e6f2ea" },
  input: { borderWidth: 1, borderColor: "#cfd6d1", borderRadius: 10, padding: 12, color: "#1b1f1c", minHeight: 70 },
  primary: { backgroundColor: "#1f6b3a", borderRadius: 10, padding: 14, alignItems: "center" },
  primaryText: { color: "#fff", fontWeight: "700" },
  off: { opacity: 0.5 },
  cancel: { color: "#444b46" },
  blocked: { marginTop: 16, gap: 10, paddingHorizontal: 16 },
  row: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", paddingVertical: 6 },
  unblock: { color: "#1f6b3a", fontWeight: "600" },
});
