# Remote access

`ouroboros rc` (long form `ouroboros remote-control`) lets you use the page from a phone. It runs `tailscale serve` in the foreground as a child process, proxying `https://<machine>.<tailnet>.ts.net:<port>` (the same port as the local server) to the server on `127.0.0.1`, and prints that Phone URL with the token, plus a QR code of it. Requirements: Tailscale on the Mac and on the phone, signed in to the same tailnet, with MagicDNS and HTTPS certificates enabled for the tailnet (in the admin console's DNS page). Both the URL's token and therefore the QR code change at every launch. The first load may take a few seconds while Tailscale issues the certificate.

Remote control can also be turned on while ouroboros runs: press `r` in the terminal, or send `/rc` (or `/remote-control`) in a composer, which shows the Phone URL in the chat. Send `/rc off` (or `/remote-control off`) to turn it off again: the `tailscale serve` child stops and the Phone URL stops working until remote control is turned on again. Sent from the phone, it asks first, since that page then disconnects.

- Anyone in your tailnet who has the URL can drive the agents, exactly as from the Mac.
- The Mac must stay awake; the wake lock only holds it awake while agents are working.
- The proxy stops when ouroboros quits. If ouroboros is killed with SIGKILL, the `tailscale serve` child may outlive it: check `tailscale serve status` and remove it with `tailscale serve --https=<port> off`. Ouroboros never runs `tailscale funnel` or `tailscale serve reset`.


## Notifications on the phone

Ouroboros can notify your phone through [ntfy](https://ntfy.sh), a free notification app for iPhone and Android, when a task finishes or an agent needs your permission or an answer. Notifications arrive while the phone is locked, and nothing needs to be added to the Home Screen.

1. Install the ntfy app on the phone.
2. In the page's Settings, under Phone notifications, click **Random topic** (or enter the URL of a topic on your own ntfy server, and its access token if it needs one).
3. Subscribe to the same topic in the ntfy app: tap +, and enter the topic name (the part after `ntfy.sh/`); for your own server, turn on "Use another server" and enter its address.
4. Click **Send test** to check that a notification arrives.

The topic is saved in `~/.ouroboros/settings.json` and used by every launch. A notification is sent for every session, not just the one on show, and only while no Ouroboros page is in the foreground: while you are using the page on the Mac or the phone, nothing is sent. When remote control is on, tapping the notification opens that session's Phone URL.

- On the public ntfy.sh server, anyone who knows the topic name can read its notifications, so use a long random topic (as **Random topic** makes), or your own ntfy server with access control. Notifications carry the task's first line and, with remote control, the Phone URL with its token, which only works from inside your tailnet.
- Notifications go from the Mac to the ntfy server over the internet (or your tailnet, for a server there), and from there to the phone through Apple's or Google's push service.
- To stop them, clear the topic URL in Settings.
