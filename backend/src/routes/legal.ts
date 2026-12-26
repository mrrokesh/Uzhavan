import { Router } from "express";

const CONTACT = "rokeshuvaraj1@gmail.com";

const page = (title: string, body: string) => `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${title} - Uzhavan</title>
<style>body{font:16px/1.6 system-ui,sans-serif;max-width:680px;margin:0 auto;padding:24px;color:#1b1f1c;background:#fff}h1,h2{color:#157A32;line-height:1.25}</style>
</head><body>${body}</body></html>`;

const mail = `<a href="mailto:${CONTACT}">${CONTACT}</a>`;

const privacy = page(
  "Privacy policy",
  `<h1>Uzhavan privacy policy</h1>
<p>Last updated 26 December 2026. This policy covers the <b>Uzhavan</b> and <b>Uzhavan Buy</b> apps.</p>
<h2>What we collect</h2>
<ul>
<li>Account details: name, email address, phone number and password (stored only as a hash).</li>
<li>Profile details: business, farm, district, village and warehouse details; vehicle model and number plate for drivers.</li>
<li>Verification documents you choose to upload, such as a farmer card, land record, GST or MSME certificate, PAN, driving licence and vehicle papers. These are encrypted.</li>
<li>Photos you take or pick for your profile and crop listings.</li>
<li>Activity: listings, requests, orders, trips, payments, payouts, reviews, chat messages and support tickets.</li>
<li>A notification token for your device, and error reports from the app.</li>
</ul>
<h2>Why we use it</h2>
<p>To run the marketplace: sign you in, show listings, arrange orders and transport, take payments, verify sellers and drivers, send notifications, answer support requests and prevent fraud.</p>
<h2>Who sees it</h2>
<p>The other party to a trade sees what they need to complete it, such as names, ratings, locations, phone numbers and vehicle numbers. We use service providers: Razorpay for payments, MSG91 for SMS, Rokesh Notify for email, Expo and Google Firebase for notifications, and Rokesh Cloud for hosting. We do not sell your data or show advertising. We disclose data when the law requires it.</p>
<h2>Security and retention</h2>
<p>Data is sent over HTTPS. We keep your data while your account is open. When you delete your account we erase your personal details and uploaded documents. Order, payment and payout records are kept without your identity details for accounting and legal purposes.</p>
<h2>Your choices</h2>
<p>You can edit your profile in the app, turn off notifications in your phone settings, and <a href="/delete-account">delete your account</a>.</p>
<h2>Children</h2>
<p>The apps are for people aged 18 and over.</p>
<h2>Contact</h2>
<p>${mail}</p>`,
);

const deletion = page(
  "Delete your account",
  `<h1>Delete your Uzhavan or Uzhavan Buy account</h1>
<h2>In the app</h2>
<ol><li>Sign in and open your profile or account tab.</li><li>Tap <b>Delete account</b>.</li><li>Enter your password and confirm.</li></ol>
<h2>Without the app</h2>
<p>Email ${mail} from the address on your account with the subject "Delete my account". We delete it within 30 days.</p>
<h2>What is deleted</h2>
<p>Your name, email, phone, address details, identity numbers, verification documents, photos, chats, support tickets and notification tokens.</p>
<h2>What is kept</h2>
<p>Order, payment and payout records, without your identity details, for accounting and legal purposes. An account with a paid order, trip or payout still in progress can be deleted once that is completed.</p>`,
);

export const legalRouter = Router();
legalRouter.get("/privacy", (_req, res) => void res.type("html").send(privacy));
legalRouter.get("/delete-account", (_req, res) => void res.type("html").send(deletion));
