import { useEffect, useState } from "react";
import { ActivityIndicator, View } from "react-native";
import { useQueryClient } from "@tanstack/react-query";
import { Ionicons } from "@expo/vector-icons";
import { createBottomTabNavigator } from "@react-navigation/bottom-tabs";
import {
  NavigationContainer,
  DefaultTheme,
  createNavigationContainerRef,
} from "@react-navigation/native";
import { createNativeStackNavigator } from "@react-navigation/native-stack";
import { AnimatedLogo } from "../components/AnimatedLogo";
import { Logo } from "../components/Logo";
import { AppProvider } from "../context/AppContext";
import { useAuth } from "../context/AuthContext";

import { ChooseRole, CreateAccount, Login } from "../screens/Auth";
import { WrongApp } from "../screens/WrongApp";
import { ForgotPassword } from "../screens/ForgotPassword";
import { Reconnect } from "../screens/Reconnect";
import { servesRole } from "../lib/appInfo";
import { listenForNotifications } from "../lib/push";

// Buyer
import { BookTruckOrder, ConfirmPurchase, QuantityConfirmed } from "../screens/AcceptFlow";
import { CropDetail } from "../screens/CropDetail";
import { Checkout } from "../screens/Checkout";
import { FarmerProfile } from "../screens/FarmerProfile";
import { HomeFeed } from "../screens/HomeFeed";
import { MyOrders, Profile } from "../screens/OrdersProfile";
import { RequestDetails, RequestSent, ReviewRequest, SelectQuantity } from "../screens/RequestFlow";
import { DeliveryCompleted, ReviewBooking, TrackTruck } from "../screens/TripFlow";
import { BookTrackHome, ChooseOrder, NearbyTrucks, PickupDelivery, TruckDetails } from "../screens/TruckFlow";

// Farmer
import { FarmerHome } from "../screens/farmer/FarmerHome";
import { Listings } from "../screens/farmer/Listings";
import { CropForm } from "../screens/farmer/CropForm";
import { FarmerRequests } from "../screens/farmer/Requests";
import { FarmerRequestDetail } from "../screens/farmer/RequestDetail";
import { FarmerAccount } from "../screens/farmer/FarmerAccount";
import { Demand } from "../screens/farmer/Demand";
import { BuyerDetail } from "../screens/farmer/BuyerDetail";
import { FarmerPayouts } from "../screens/farmer/Payouts";

// Driver
import { DriverJobs } from "../screens/driver/Jobs";
import { DriverTrips } from "../screens/driver/Trips";
import { TripDetail } from "../screens/driver/TripDetail";
import { DriverAccount } from "../screens/driver/DriverAccount";

// Shared
import { Verification } from "../screens/shared/Verification";
import { Help, MyTickets, NewTicket, TicketDetail } from "../screens/shared/Support";
import { Announcements } from "../screens/shared/Announcements";
import { ChatThread, Messages } from "../screens/shared/Messages";
import { Assistant } from "../screens/shared/Assistant";
import { Notifications } from "../screens/shared/Notifications";

import { colors } from "../theme";
import type {
  AuthStackParamList,
  DriverStackParamList,
  DriverTabParamList,
  FarmerStackParamList,
  FarmerTabParamList,
  RootStackParamList,
  TabParamList,
} from "./types";

const AuthStackNav = createNativeStackNavigator<AuthStackParamList>();
const BuyerStack = createNativeStackNavigator<RootStackParamList>();
const BuyerTab = createBottomTabNavigator<TabParamList>();
const FarmerStack = createNativeStackNavigator<FarmerStackParamList>();
const FarmerTab = createBottomTabNavigator<FarmerTabParamList>();
const DriverStack = createNativeStackNavigator<DriverStackParamList>();
const DriverTab = createBottomTabNavigator<DriverTabParamList>();

export const navigationRef = createNavigationContainerRef();

/**
 * What happens when a notification arrives or is tapped.
 *
 * Arriving refreshes the bell, so the badge is right the moment the app is
 * looked at. Tapping opens the thing it was about — a notification that dumps
 * you on the home screen has wasted the tap.
 *
 * The subscription is set up through lib/push, which loads expo-notifications
 * lazily. Importing it here directly would crash the app on launch inside Expo
 * Go, where remote push no longer exists.
 */
function useNotificationRouting() {
  const qc = useQueryClient();

  useEffect(() => {
    let teardown: (() => void) | undefined;
    let cancelled = false;

    void listenForNotifications({
      onReceived: () => qc.invalidateQueries({ queryKey: ["announcements"] }),
      onTapped: (data) => {
        if (!navigationRef.isReady()) return;
        if (data.kind === "announcement") {
          // @ts-expect-error — the screen exists in every role's stack, but the
          // three param lists are separate types and this ref is untyped.
          navigationRef.navigate("Announcements");
        }
      },
    }).then((stop) => {
      if (cancelled) stop();
      else teardown = stop;
    });

    return () => {
      cancelled = true;
      teardown?.();
    };
  }, [qc]);
}

const theme = {
  ...DefaultTheme,
  colors: { ...DefaultTheme.colors, background: colors.cream },
};

const stackOptions = { headerShown: false, animation: "slide_from_right" } as const;

function tabOptions(icons: Record<string, [keyof typeof Ionicons.glyphMap, keyof typeof Ionicons.glyphMap]>) {
  return ({ route }: { route: { name: string } }) => ({
    headerShown: false,
    tabBarActiveTintColor: colors.forest,
    tabBarInactiveTintColor: colors.faint,
    tabBarLabelStyle: { fontSize: 10, fontWeight: "600" as const },
    tabBarStyle: { backgroundColor: colors.white, borderTopColor: colors.line },
    tabBarIcon: ({ color }: { color: string }) => {
      const pair = icons[route.name];
      return <Ionicons name={pair[1]} size={20} color={color} />;
    },
  });
}

// ---- Buyer -----------------------------------------------------------------

function BuyerTabs() {
  return (
    <BuyerTab.Navigator
      screenOptions={tabOptions({
        Home: ["home", "home-outline"],
        BookTrack: ["car", "car-outline"],
        Orders: ["clipboard", "clipboard-outline"],
        Profile: ["person", "person-outline"],
      })}
    >
      <BuyerTab.Screen name="Home" component={HomeFeed} />
      <BuyerTab.Screen name="BookTrack" component={BookTrackHome} options={{ title: "Trucks" }} />
      <BuyerTab.Screen name="Orders" component={MyOrders} options={{ title: "My Orders" }} />
      <BuyerTab.Screen name="Profile" component={Profile} />
    </BuyerTab.Navigator>
  );
}

function BuyerApp() {
  return (
    <AppProvider>
      <BuyerStack.Navigator screenOptions={stackOptions}>
        <BuyerStack.Screen name="Tabs" component={BuyerTabs} />
        <BuyerStack.Screen name="CropDetail" component={CropDetail} />
        <BuyerStack.Screen name="FarmerProfile" component={FarmerProfile} />
        <BuyerStack.Screen name="SelectQuantity" component={SelectQuantity} />
        <BuyerStack.Screen name="ReviewRequest" component={ReviewRequest} />
        <BuyerStack.Screen name="RequestSent" component={RequestSent} />
        <BuyerStack.Screen name="RequestDetails" component={RequestDetails} />
        <BuyerStack.Screen name="ConfirmPurchase" component={ConfirmPurchase} />
        <BuyerStack.Screen name="QuantityConfirmed" component={QuantityConfirmed} />
        <BuyerStack.Screen name="BookTruckOrder" component={BookTruckOrder} />
        <BuyerStack.Screen name="ChooseOrder" component={ChooseOrder} />
        <BuyerStack.Screen name="PickupDelivery" component={PickupDelivery} />
        <BuyerStack.Screen name="NearbyTrucks" component={NearbyTrucks} />
        <BuyerStack.Screen name="TruckDetails" component={TruckDetails} />
        <BuyerStack.Screen name="ReviewBooking" component={ReviewBooking} />
        <BuyerStack.Screen name="TrackTruck" component={TrackTruck} />
        <BuyerStack.Screen name="DeliveryCompleted" component={DeliveryCompleted} />
        <BuyerStack.Screen name="Verification" component={Verification} />
        <BuyerStack.Screen name="Help" component={Help} />
        <BuyerStack.Screen name="MyTickets" component={MyTickets} />
        <BuyerStack.Screen name="NewTicket" component={NewTicket} />
        <BuyerStack.Screen name="TicketDetail" component={TicketDetail} />
        <BuyerStack.Screen name="Announcements" component={Announcements} />
        <BuyerStack.Screen name="Notifications" component={Notifications} />
        <BuyerStack.Screen name="Checkout" component={Checkout} />
        <BuyerStack.Screen name="Messages" component={Messages} />
        <BuyerStack.Screen name="ChatThread" component={ChatThread} />
        <BuyerStack.Screen name="Assistant" component={Assistant} />
      </BuyerStack.Navigator>
    </AppProvider>
  );
}

// ---- Farmer ----------------------------------------------------------------

function FarmerTabs() {
  return (
    <FarmerTab.Navigator
      screenOptions={tabOptions({
        FarmerHome: ["home", "home-outline"],
        Listings: ["grid", "grid-outline"],
        Requests: ["mail", "mail-outline"],
        FarmerAccount: ["person", "person-outline"],
      })}
    >
      <FarmerTab.Screen name="FarmerHome" component={FarmerHome} options={{ title: "Home" }} />
      <FarmerTab.Screen name="Listings" component={Listings} options={{ title: "My Crops" }} />
      <FarmerTab.Screen name="Requests" component={FarmerRequests} />
      <FarmerTab.Screen name="FarmerAccount" component={FarmerAccount} options={{ title: "Profile" }} />
    </FarmerTab.Navigator>
  );
}

function FarmerApp() {
  return (
    <FarmerStack.Navigator screenOptions={stackOptions}>
      <FarmerStack.Screen name="FarmerTabs" component={FarmerTabs} />
      <FarmerStack.Screen name="CropForm" component={CropForm} />
      <FarmerStack.Screen name="FarmerRequestDetail" component={FarmerRequestDetail} />
      <FarmerStack.Screen name="Verification" component={Verification} />
      <FarmerStack.Screen name="Help" component={Help} />
      <FarmerStack.Screen name="MyTickets" component={MyTickets} />
      <FarmerStack.Screen name="NewTicket" component={NewTicket} />
      <FarmerStack.Screen name="TicketDetail" component={TicketDetail} />
      <FarmerStack.Screen name="Announcements" component={Announcements} />
      <FarmerStack.Screen name="Notifications" component={Notifications} />
      <FarmerStack.Screen name="Demand" component={Demand} />
      <FarmerStack.Screen name="BuyerDetail" component={BuyerDetail} />
      <FarmerStack.Screen name="FarmerPayouts" component={FarmerPayouts} />
      <FarmerStack.Screen name="Messages" component={Messages} />
      <FarmerStack.Screen name="ChatThread" component={ChatThread} />
      <FarmerStack.Screen name="Assistant" component={Assistant} />
    </FarmerStack.Navigator>
  );
}

// ---- Driver ----------------------------------------------------------------

function DriverTabs() {
  return (
    <DriverTab.Navigator
      screenOptions={tabOptions({
        Jobs: ["flash", "flash-outline"],
        Trips: ["navigate", "navigate-outline"],
        DriverAccount: ["person", "person-outline"],
      })}
    >
      <DriverTab.Screen name="Jobs" component={DriverJobs} />
      <DriverTab.Screen name="Trips" component={DriverTrips} options={{ title: "My Trips" }} />
      <DriverTab.Screen name="DriverAccount" component={DriverAccount} options={{ title: "Profile" }} />
    </DriverTab.Navigator>
  );
}

function DriverApp() {
  return (
    <DriverStack.Navigator screenOptions={stackOptions}>
      <DriverStack.Screen name="DriverTabs" component={DriverTabs} />
      <DriverStack.Screen name="TripDetail" component={TripDetail} />
      <DriverStack.Screen name="Verification" component={Verification} />
      <DriverStack.Screen name="Help" component={Help} />
      <DriverStack.Screen name="MyTickets" component={MyTickets} />
      <DriverStack.Screen name="NewTicket" component={NewTicket} />
      <DriverStack.Screen name="TicketDetail" component={TicketDetail} />
      <DriverStack.Screen name="Announcements" component={Announcements} />
      <DriverStack.Screen name="Assistant" component={Assistant} />
    </DriverStack.Navigator>
  );
}

// ---- Root ------------------------------------------------------------------

function AuthStack() {
  return (
    <AuthStackNav.Navigator screenOptions={stackOptions}>
      <AuthStackNav.Screen name="Login" component={Login} />
      <AuthStackNav.Screen name="ChooseRole" component={ChooseRole} />
      <AuthStackNav.Screen name="CreateAccount" component={CreateAccount} />
      <AuthStackNav.Screen name="ForgotPassword" component={ForgotPassword} />
    </AuthStackNav.Navigator>
  );
}

/**
 * What shows while the app wakes up. The first time, the sprout grows; it
 * plays once per launch so a later reconnect doesn't replay it.
 */
function BootSplash({ intro, onDone }: { intro: boolean; onDone: () => void }) {
  return (
    <View style={{ flex: 1, backgroundColor: colors.white, alignItems: "center", justifyContent: "center", gap: 16 }}>
      {intro ? (
        <AnimatedLogo size={120} onDone={onDone} />
      ) : (
        <>
          <Logo />
          <ActivityIndicator color={colors.forest} />
        </>
      )}
    </View>
  );
}

export function RootNavigator() {
  const { ready, offline, token, role } = useAuth();
  const [introDone, setIntroDone] = useState(false);
  useNotificationRouting();

  return (
    <NavigationContainer theme={theme} ref={navigationRef}>
      {!introDone || !ready ? (
        <BootSplash intro={!introDone} onDone={() => setIntroDone(true)} />
      ) : offline ? (
        // Saved session we couldn't confirm. Not a logout — offer a retry.
        <Reconnect />
      ) : !token ? (
        <AuthStack />
      ) : !servesRole(role) ? (
        // A valid account, but for the other app — or for the web console.
        <WrongApp />
      ) : role === "FARMER" ? (
        <FarmerApp />
      ) : role === "DRIVER" ? (
        <DriverApp />
      ) : (
        <BuyerApp />
      )}
    </NavigationContainer>
  );
}
