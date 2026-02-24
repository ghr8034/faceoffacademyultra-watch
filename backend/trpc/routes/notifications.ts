import * as z from "zod";
import { createTRPCRouter, publicProcedure } from "../create-context";

interface DeviceRegistration {
  deviceToken: string;
  userEmail: string;
  state: string;
  city: string;
  latitude: number;
  longitude: number;
  registeredAt: string;
}

const deviceRegistry: Map<string, DeviceRegistration> = new Map();

export const notificationsRouter = createTRPCRouter({
  registerDevice: publicProcedure
    .input(
      z.object({
        deviceToken: z.string().min(1),
        userEmail: z.string().email(),
        state: z.string().min(2).max(2),
        city: z.string().optional(),
        latitude: z.number().optional(),
        longitude: z.number().optional(),
      })
    )
    .mutation(({ input }) => {
      deviceRegistry.set(input.deviceToken, {
        deviceToken: input.deviceToken,
        userEmail: input.userEmail,
        state: input.state.toUpperCase(),
        city: input.city || "",
        latitude: input.latitude || 0,
        longitude: input.longitude || 0,
        registeredAt: new Date().toISOString(),
      });

      return { success: true, message: "Device registered for push notifications" };
    }),

  unregisterDevice: publicProcedure
    .input(z.object({ deviceToken: z.string().min(1) }))
    .mutation(({ input }) => {
      deviceRegistry.delete(input.deviceToken);
      return { success: true };
    }),

  sendToState: publicProcedure
    .input(
      z.object({
        state: z.string().min(2).max(2),
        title: z.string().min(1),
        body: z.string().min(1),
        adminKey: z.string().min(1),
        city: z.string().optional(),
      })
    )
    .mutation(async ({ input }) => {
      const expectedKey = process.env.ADMIN_API_KEY || "foa-admin-2024";
      if (input.adminKey !== expectedKey) {
        throw new Error("Unauthorized: Invalid admin key");
      }

      const targetState = input.state.toUpperCase();
      const targetCity = input.city || "";

      let targetDevices = Array.from(deviceRegistry.values()).filter(
        (d) => d.state === targetState
      );

      if (targetCity) {
        targetDevices = targetDevices.filter(
          (d) => d.city.toLowerCase() === targetCity.toLowerCase()
        );
      }

      if (targetDevices.length === 0) {
        const locationLabel = targetCity
          ? `${targetCity}, ${targetState}`
          : targetState;
        return {
          success: true,
          sent: 0,
          message: `No registered devices found in ${locationLabel}`,
        };
      }

      const apnsKeyId = process.env.APNS_KEY_ID;
      const apnsTeamId = process.env.APNS_TEAM_ID;
      const apnsKey = process.env.APNS_SIGNING_KEY;
      const bundleId = process.env.BUNDLE_ID || "app.rork.faceoffacademy-clone";

      if (!apnsKeyId || !apnsTeamId || !apnsKey) {
        return {
          success: false,
          sent: 0,
          message:
            "APNs credentials not configured. Set APNS_KEY_ID, APNS_TEAM_ID, and APNS_SIGNING_KEY environment variables.",
          devicesInState: targetDevices.length,
        };
      }

      let sentCount = 0;
      const errors: string[] = [];

      for (const device of targetDevices) {
        try {
          const jwt = await generateAPNsJWT(apnsTeamId, apnsKeyId, apnsKey);
          const payload = {
            aps: {
              alert: {
                title: input.title,
                body: input.body,
              },
              sound: "default",
              badge: 1,
            },
            url: "https://www.thefaceoffacademy.com",
          };

          const response = await fetch(
            `https://api.push.apple.com/3/device/${device.deviceToken}`,
            {
              method: "POST",
              headers: {
                authorization: `bearer ${jwt}`,
                "apns-topic": bundleId,
                "apns-push-type": "alert",
                "apns-priority": "10",
                "content-type": "application/json",
              },
              body: JSON.stringify(payload),
            }
          );

          if (response.ok) {
            sentCount++;
          } else {
            const errorBody = await response.text();
            errors.push(`${device.userEmail}: ${response.status} - ${errorBody}`);
            if (response.status === 410) {
              deviceRegistry.delete(device.deviceToken);
            }
          }
        } catch (err) {
          errors.push(`${device.userEmail}: ${String(err)}`);
        }
      }

      const locationLabel = targetCity
        ? `${targetCity}, ${targetState}`
        : targetState;

      return {
        success: true,
        sent: sentCount,
        total: targetDevices.length,
        message: `Sent ${sentCount}/${targetDevices.length} notifications to ${locationLabel}`,
        errors: errors.length > 0 ? errors : undefined,
      };
    }),

  sendToMultipleStates: publicProcedure
    .input(
      z.object({
        states: z.array(z.string().min(2).max(2)).min(1),
        title: z.string().min(1),
        body: z.string().min(1),
        adminKey: z.string().min(1),
      })
    )
    .mutation(async ({ input }) => {
      const expectedKey = process.env.ADMIN_API_KEY || "foa-admin-2024";
      if (input.adminKey !== expectedKey) {
        throw new Error("Unauthorized: Invalid admin key");
      }

      const targetStates = input.states.map((s) => s.toUpperCase());

      const targetDevices = Array.from(deviceRegistry.values()).filter((d) =>
        targetStates.includes(d.state)
      );

      if (targetDevices.length === 0) {
        return {
          success: true,
          sent: 0,
          total: 0,
          message: `No registered devices found in selected states`,
        };
      }

      const apnsKeyId = process.env.APNS_KEY_ID;
      const apnsTeamId = process.env.APNS_TEAM_ID;
      const apnsKey = process.env.APNS_SIGNING_KEY;
      const bundleId = process.env.BUNDLE_ID || "app.rork.faceoffacademy-clone";

      if (!apnsKeyId || !apnsTeamId || !apnsKey) {
        return {
          success: false,
          sent: 0,
          total: 0,
          message:
            "APNs credentials not configured. Set APNS_KEY_ID, APNS_TEAM_ID, and APNS_SIGNING_KEY environment variables.",
        };
      }

      let sentCount = 0;
      const errors: string[] = [];

      for (const device of targetDevices) {
        try {
          const jwt = await generateAPNsJWT(apnsTeamId, apnsKeyId, apnsKey);
          const payload = {
            aps: {
              alert: {
                title: input.title,
                body: input.body,
              },
              sound: "default",
              badge: 1,
            },
            url: "https://www.thefaceoffacademy.com",
          };

          const response = await fetch(
            `https://api.push.apple.com/3/device/${device.deviceToken}`,
            {
              method: "POST",
              headers: {
                authorization: `bearer ${jwt}`,
                "apns-topic": bundleId,
                "apns-push-type": "alert",
                "apns-priority": "10",
                "content-type": "application/json",
              },
              body: JSON.stringify(payload),
            }
          );

          if (response.ok) {
            sentCount++;
          } else {
            const errorBody = await response.text();
            errors.push(`${device.userEmail}: ${response.status} - ${errorBody}`);
            if (response.status === 410) {
              deviceRegistry.delete(device.deviceToken);
            }
          }
        } catch (err) {
          errors.push(`${device.userEmail}: ${String(err)}`);
        }
      }

      const stateLabel = targetStates.length <= 5
        ? targetStates.join(", ")
        : `${targetStates.length} states`;

      return {
        success: true,
        sent: sentCount,
        total: targetDevices.length,
        message: `Sent ${sentCount}/${targetDevices.length} notifications to ${stateLabel}`,
        errors: errors.length > 0 ? errors : undefined,
      };
    }),

  getRegisteredStates: publicProcedure.query(() => {
    const stateCounts: Record<string, number> = {};
    for (const device of deviceRegistry.values()) {
      stateCounts[device.state] = (stateCounts[device.state] || 0) + 1;
    }
    return { states: stateCounts };
  }),

  getRegisteredCities: publicProcedure.query(() => {
    const citiesByState: Record<string, Record<string, number>> = {};
    for (const device of deviceRegistry.values()) {
      if (!device.city) continue;
      if (!citiesByState[device.state]) {
        citiesByState[device.state] = {};
      }
      citiesByState[device.state][device.city] =
        (citiesByState[device.state][device.city] || 0) + 1;
    }
    return { cities: citiesByState };
  }),

  getStats: publicProcedure.query(() => {
    const devices = Array.from(deviceRegistry.values());
    return {
      totalDevices: deviceRegistry.size,
      states: Array.from(new Set(devices.map((d) => d.state))).sort(),
      cities: Array.from(
        new Set(devices.filter((d) => d.city).map((d) => `${d.city}, ${d.state}`))
      ).sort(),
    };
  }),
});

async function generateAPNsJWT(
  teamId: string,
  keyId: string,
  signingKey: string
): Promise<string> {
  const header = btoa(JSON.stringify({ alg: "ES256", kid: keyId }))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");

  const now = Math.floor(Date.now() / 1000);
  const claims = btoa(JSON.stringify({ iss: teamId, iat: now }))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");

  const unsignedToken = `${header}.${claims}`;

  const keyData = signingKey
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s/g, "");

  const binaryKey = Uint8Array.from(atob(keyData), (c) => c.charCodeAt(0));

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    binaryKey,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"]
  );

  const signature = await crypto.subtle.sign(
    { name: "ECDSA", hash: "SHA-256" },
    cryptoKey,
    new TextEncoder().encode(unsignedToken)
  );

  const sig = btoa(String.fromCharCode(...new Uint8Array(signature)))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");

  return `${unsignedToken}.${sig}`;
}
