---
name: own-flight
description: Try a format with one of the user's own routes or filed flight plans from autorouter. Use it when the user wants to see a format with a real flight, or asks about bpack login, routes, flights or fetch.
---

# Try a format with a real flight

1. **Log in.** Try `./bpack routes`. If it asks for a login, the user has to do that: ask them to run `./bpack login`
   (`.\bpack login` in PowerShell and cmd) in a terminal of their own. It asks for the password. Never ask for the password yourself, and never pass it on.
   The account needs access to the API, which [autorouter support](https://www.autorouter.aero/support) gives.
2. **Choose.** `./bpack routes` lists the routes calculated last, `./bpack flights` the filed flight plans. If the user has
   not said which one, show them the list. A route does not have to be filed; they can calculate one on the website first.
3. **Get it.** `./bpack fetch <id> --name <name>`. autorouter computes the flight with current weather. That can take some
   minutes, so allow 10 minutes. The data goes to `flights/private/<name>.lua`, which git ignores.
4. **Print it.** `./bpack render <format> --flight <name>`.
5. **Look at it.** The pages can have names and phone numbers. Ask the user whether you may open them. If not, tell them
   which PDF in `build/` to open, and let them describe what is wrong.

Real flights show things the test flights don't have. If you fix something, print the test flights again, too. If a
test flight should have caught it, tell the user, but don't copy the real data into `flights/`.

If the user no longer needs a flight, offer to delete its file in `flights/private/` and its pages in `build/`.
