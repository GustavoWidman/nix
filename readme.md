# r3dlust's nix config collection

my entire digital life, codified and trapped in a repository.

this repository manages the configuration for my machines across nixos and
macos. it is declarative, which means new machines don't get hand-configured
into a weird bespoke snowflake. they get a host folder, a flake, secrets, and a
deploy command.

## infrastructure overview

this flake currently knows about 6 hosts:

- **`laptop-mac`** (darwin, aarch64): my daily driver macbook. runs rift,
  ghostty, homebrew bits, and the usual macos crimes.
- **`altar`** (darwin, aarch64): a headless mac mini dev server that exists to
  run ai agents. gets the dev toolchain, but no window manager, no login apps,
  never sleeps, and comes back on its own after a power cut.
- **`desktop-nixos`** (nixos, x86_64): my main linux desktop, the nvidia box
  for the heavy lifting. its desktop session isn't managed here (yet).
- **`lab`** (nixos, x86_64): a remote dev server that runs at home 24/7. i ssh
  into it from anywhere and use it for development work that shouldn't depend
  on whichever laptop is open.
- **`oracle-1`** (nixos, aarch64): oracle cloud server. formerly the awkward
  arch box waiting to be ported; now part of the flake like a civilized machine,
  just not on linux. it boots [epitaph](https://github.com/GustavoWidman/epitaph-os),
  my own kernel, and falls back to nixos by itself when that goes wrong.
- **`oracle-2`** (nixos, aarch64): oracle cloud server that handles backend
  routing and serves most of my personal projects that need to be online.

## deployment

every deployment goes through [coeus](#coeus): pushing to `main` rolls the
whole fleet, and `coeus deploy` does the same by hand for any set of machines.
for the machine you're sitting at, `nh` works too:

```bash
# rebuild the current nixos machine
nh os switch .

# rebuild the current mac
nh darwin switch .
```

every machine also lists the nixos servers and dev-servers (lab, oracle-1 and
oracle-2, picked by `lib.isBuilder`) as remote builders for their architecture,
as `ssh-ng://build@<host>.tail4a3ea.ts.net`, and knows their ssh host keys from
`hosts/<name>/host.pub`. the builders go by their tailnet names because root
shares everyone's ssh aliases, and those bring login keys of their own. the
macs and desktop-nixos take no builds and have no `build` user.

## ssh

sshd answers the tailnet and nobody else. on nixos the firewall opens its port
on `tailscale0` alone. macos's firewall goes by app, not by interface, so there
the port still answers, and sshd hangs up on every address outside the tailnet
before it can try to log in. the `oracle-1` and `oracle-2` aliases go by tailnet
names for the same reason.

the price: a machine whose tailscaled is down takes no ssh at all, not even from
the desk next to it. that leaves its own console.

## coeus

every machine also runs `coeusd`, the daemon half of
[coeus](https://github.com/GustavoWidman/coeus), my own deployment tool. it
listens on the tailnet (port 45729, `tailscale0` only on nixos), builds and
activates its own configuration from this repo when told to, and rolls itself
back if the new generation cuts it off the network. the `coeus` cli comes along
with it, already pointed at the whole fleet, which is read straight from the
`hosts/` folders. adding a host folder is all it takes to join.

```bash
# switch the whole fleet to main, lab first as the canary
coeus deploy @all --ref main --canary @canary

# only the nixos servers, and only on the next boot
coeus deploy @server --boot

# watch every machine, including rollouts nobody started from this terminal
coeus watch
```

nobody has to start rollouts by hand, though. every push to `main` makes
`.github/workflows/deploy.yml` join the tailnet as `tag:ci` and run
`coeus deploy` on the pushed commit: lab goes first, everyone else follows if
it survives, and any reachable machine failing fails the run. when the whole
fleet switches cleanly, the workflow moves the `deployed` branch to that
commit and runs `coeus catch-up`, so every machine that answers sees it moved
at once. machines that were asleep or offline look `deployed` up as soon as
they come back, and every 15 minutes after, and catch up on their own.

every machine reaches the tailnet without a click, as `tag:fleet`. the key in
`modules/common/tailscale/auth-key.age`, which every machine can open, is the
secret of a tailscale oauth client allowed to write auth keys for that tag: it
never expires, and a machine it signs in joins preauthorized, owned by the tag
rather than a person, with key expiry off. `tailscale.enable` (with
`tailscale.exit-node`, `tailscale.advertise-routes`, `tailscale.accept-routes`
and `tailscale.tags`)
drives both platforms, and it is on by default. nixos signs in through
`services.tailscale.authKeyFile`. on a mac, nix-darwin runs `tailscaled`, and a
`tailscale-autoconnect` launchd daemon runs `tailscale up` with the key
whenever `tailscaled` says it needs a login, retrying a few times before giving
up (see `/var/log/tailscale-autoconnect.log`). a mac already signed in is left
alone. the Tailscale app runs a tailscale of its own, so a mac running
`tailscaled` must not have the app installed too.

deploys also push notifications to my phone and desktop, through the
dashboard at `coeus.r3dlust.com`: one summary per deploy, from the terminal or
from CI, and a note whenever a machine catches up or gives up catching up.
that's all this channel carries; outages and every other alert come from
[phoebe](#phoebe). the key that signs them and the list of devices are
`modules/common/coeus/push/vapid.age` and `subscriptions.age`; every machine
opens both, and CI opens them in memory with `COEUS_PUSH_IDENTITY`, the private
half of `.github/ci.pub`. a device subscribes in the dashboard's settings, which
show the entry to add:

```bash
agenix -e modules/common/coeus/push/subscriptions.age   # paste the entry into the array
```

commit it and deploy, and `coeus push test` says hello to every device on the
list.

the dashboard also gives orders: deploy, cancel, catch up, roll back, reboot.
it takes them only on the tailnet, from a signed-in device that the tailnet
policy grants `r3dlust.com/cap/coeus`, and the four serving machines hold the
fleet key for it (`services.coeus.web.control` in `modules/common/tunnel.nix`).
the grant names my own devices one by one and never `tag:fleet`: whatever runs
on a server could otherwise sign in from there and deploy to everything else.

one-time step on each mac: nix-darwin needs full disk access to create or
delete users, and only a person can grant it. coeus runs activations under its
own `coeus-launcher`, installed once and never replaced, so the grant outlives
every update. run `coeus doctor --fix` on the mac and drag `coeus-launcher` into
the list it opens. routine deployments work without it.

## flake updates

input updates arrive as a pull request. every night at 00:17 (brt),
`.github/workflows/flake-update.yml` updates the flake's inputs on `main` and
keeps exactly one pull request, on the `flake-update` branch, holding
whatever is waiting. `.github/flake-update/inputs.toml` splits the inputs it
tracks into two lists:

- **triggers** open the pull request when they move.
- **passengers** ride along: they're updated when a trigger moved, or on any
  run while the pull request is open, but never open one on their own,
  because nobody needs a pull request for every homebrew-core commit.

every root input is in one of the two, so nothing is bumped by hand anymore.

state versions move with their inputs too. nixos hosts take the release
nixpkgs declares (`modules/linux/state-version.nix`), macs the newest state
version nix-darwin knows (`modules/macos/state-version.nix`), and
home-manager profiles the release home-manager declares
(`modules/common/home-manager.nix`), so a bump that crosses a release hands
every host the new release's defaults, for the data it already has as well. a
host whose data has to migrate first sets its own `system.stateVersion` until
it has, and `coeus bootstrap` writes none into a new host.

an input pinned to a release tag, like taproot, would never move on its own,
since a tag never moves. a third list, **releases**, names those, and for
each one the bot rewrites the tag in flake.nix's url before it relocks it,
so its commit carries flake.nix along with flake.lock. an entry is either a
bare name, which follows the release github marks latest, or a table with a
regex, which follows the highest tag that fully matches it:

```toml
releases = [{ input = "taproot", tag = 'taproot-v\d+\.\d+\.\d+' }]
```

the regex has to match the whole tag, so taproot's release candidates stay
out, and "highest" is version order, numbers compared as numbers, so
`0.10.0` beats `0.9.0` and a backport tagged after a newer release doesn't
win. the bot only touches the url when it appears in flake.nix exactly once.

an input that fails to update keeps main's pin and is listed as stuck, with
its error, instead of stopping the rest.

a bump can move a host's state version along with its input. the pull request
lists every host whose state versions differ from main's, and says whether
the host's system changes with them: the bot evaluates the host again with
main's state versions forced and compares the two derivations. a system that
stays the same reads none of them; one that changes takes the new release's
defaults for data it already has, which the release notes' state version
entries describe.

every push of the branch gets checked twice. the runner evaluates all six
hosts and names any nixpkgs package that refuses to evaluate (broken,
insecure, unsupported, removed), and coeus builds the commit on every machine
that answers, without activating anything, naming the derivation that broke a
machine's build, under the pile of dependents nix fails along with it. both
show up as commit statuses and in the pull request's body, which is rebuilt
from scratch on every push, and a comment says what moved since the last one.
merging it is a push to `main`, so the usual deploy takes it from there.

- a push to `main` that touches `flake.lock` or `flake.nix`, like a manual
  bump, starts it too (`flake-update-rebase.yml`), so the pull request gets
  rebased and checked within minutes, dependabot style. pushes that touch
  anything else can't conflict with it and leave it alone.
- `gh workflow run flake-update` starts it by hand; add `-f open=true` to
  open the pull request even when only passengers moved.
- closing the pull request parks it: nothing reopens until a trigger moves
  past what the closed one had.
- commits you push to the branch are kept, and checked as soon as you push
  them. each refresh rebuilds the branch as main, the bot's commit, then
  yours, cherry-picked in order. if one no longer applies, the bot says so
  on the pull request once and leaves the branch alone.
- `FLAKE_INPUTS_TOKEN`, a fine-grained token that can read rocky-bot, is how
  the runner fetches the private input oracle-1 imports.

## file structure

the repository is structured around modularity and avoiding spaghetti code.

```text
.
├── flake.nix        # entry point. ties inputs, hosts, and lib together
├── hosts/           # machine-specific configurations
│   ├── altar/
│   ├── desktop-nixos/
│   ├── lab/
│   ├── laptop-mac/
│   ├── oracle-1/
│   └── oracle-2/
├── modules/         # shared configuration snippets
│   ├── common/      # stuff every machine gets
│   ├── desktop/     # gui stuff
│   ├── dev/         # developer tools
│   ├── linux/       # linux-only modules
│   ├── macos/       # macos-only modules
│   └── server/      # server-only modules
├── lib/             # custom nix helper functions
│   ├── system.nix   # assembles nixos and darwin configurations
│   └── values.nix   # small shared values/helpers
├── .coeus/
│   └── bootstrap.nix # what `coeus bootstrap` writes for a new machine
├── rescue/          # the live system for a usb stick
├── keys.nix         # host keys and recipient groups, read from hosts/
├── secrets.nix      # agenix rules, derived from where each secret lives
└── tests/           # vm tests, as checks.<system>
```

## code helpers & `lib`

`flake.nix` builds every machine under `hosts/` and exposes the systems through
`nixosConfigurations`, `darwinConfigurations`, top-level host aliases, and
`machineMetadata`.

the `lib/` directory is where the magic happens, it's heavily inspired off of
rgbcube/ncc's `lib` module. instead of copy-pasting massive configurations for
each host, `lib/system.nix` exports one builder, `mkSystem`.

a host is a folder: `hosts/my-host/flake.nix` holds its `metadata` (hostname,
class, type, architecture, tailnet address) and its top-level `module`, and
every other file in the folder is imported, except the `phoebe.nix` files (see
[phoebe](#phoebe)). `mkSystem` reads the class and type from the metadata,
scoops up the shared modules, adds the relevant linux/darwin and
desktop/server/dev pieces, injects overlays, and spits out a nixos or darwin
configuration.

it makes spinning up a new machine almost as easy as creating a new folder,
writing 20 lines of nix, and letting coeus bully the target into shape. in practice `coeus bootstrap` writes those 20 lines for me.

## secrets

secrets are handled by `agenix`, and nobody writes keys or rules by hand. every
machine opens its secrets with its own age host key, `/etc/age/host_key`: a
hybrid post-quantum ML-KEM-768 + X25519 key (`age-keygen -pq`), which the
machine makes itself on its first activation without one (`age.hostKey` in
`modules/common/agenix.nix`). this repository is public, so anyone can keep
every `.age` file in it until a quantum computer can break X25519, and the ssh
host keys age used to encrypt to are exactly that kind of key. the machine's
recipient sits in `hosts/<name>/age.pub`, next to its ssh host key in
`host.pub`, and `keys.nix` builds the recipient groups (`admins`, `linux`,
`darwin`, `desktop`, `dev`, `server`, `all`) from host metadata. a machine with
`admin = true;` opens every secret. age refuses to encrypt one file to both a
post-quantum and a classic recipient, so a stray ssh key in a rule fails loudly
instead of quietly opening the file to a quantum computer.

who opens a secret depends on where it lives, and `recipients` in
`.coeus/bootstrap.nix` spells it out: `hosts/<name>/` is that machine plus the
admins, `modules/common/` is everyone, and every other module directory is the
machines that import it plus the admins: `modules/linux/` and `modules/macos/`
go by platform, `modules/desktop/` to desktops, `modules/dev/` to desktops and
dev servers, `modules/server/` to servers and dev servers. one directory is
an exception: `modules/common/coeus/push/` also goes to `keys.ci`, the deploy
workflow's own key in `.github/ci.pub`, which is in no group and opens nothing
else. `secrets.nix` is
just that function applied to every `.age` file on disk, so `agenix -e` works
as usual, run as root with `-i /etc/age/host_key` on an admin (`secrets edit`
in nushell does that). a brand new secret needs its file before its rule:

```bash
touch hosts/lab/new.age && agenix -e hosts/lab/new.age < plaintext
```

after a machine joins or leaves a group, rekey before deploying, unless you
enjoy debugging boot failures over ssh. allegedly. `coeus bootstrap` does that
part on its own.

## initializing a new host

new machines join with `coeus bootstrap`, run from an admin machine against
anything that already runs nixos (a stock install is fine) or macos (it gets
determinate nix if it lacks it):

```bash
coeus bootstrap my-new-host --to nixos@192.168.1.50
```

it asks what the machine is for (server, dev server or desktop) and whether
it should be an admin, then does the whole dance:

1. writes `hosts/my-new-host/`: a `flake.nix` with its metadata and module, the
   machine's `host.pub` and `age.pub`, and on nixos its `hardware.nix` and a
   `boot.nix` keeping the boot loader it was installed with. a machine without
   an age host key gets one first, written to `/etc/age/host_key` as root.
2. creates its secrets: the main user's login key under
   `modules/common/ssh/main/`, and on nixos the root/r3dlust password, which
   it asks for.
3. rekeys every secret the new machine (or new admin) should open.
4. pushes a `coeus/bootstrap/my-new-host` branch and opens a draft pull
   request.
5. does the first switch on the machine itself, follows it live, and checks
   `coeusd` answers over the tailnet afterwards. a new mac gets
   `tailscale.enable = true;`, so that switch also signs it in to the tailnet
   with the fleet's auth key.
6. marks the pull request ready. merge it, and the next deploy tells every
   other machine about the new one.

what goes into `hosts/<name>/` and which secrets it gets is decided by
`.coeus/bootstrap.nix`, not by coeus, so changing what a new host looks like
means editing that file. stopping it halfway is fine: running the same command
again picks up where it left off. on a mac, finish with `coeus doctor --fix`
(see [coeus](#coeus)).

the first switch also closes [ssh](#ssh) to everything outside the tailnet, the
address you gave `--to` included. bootstrap goes on over the tailnet from there,
but a new machine that never joins it is left with its own console.

## rescue stick

`rescue/` is a live nixos for a usb stick, for the days when a machine has to be
taken apart from the outside. it is made for machines without a screen: it
starts by itself, takes ssh from my keys as `root@rescue.local`, and copies
itself to memory, so the stick can come out once it's up. it doesn't mount,
activate or swap onto anything it finds on the disks. that part is on whoever
logs in.

if nobody logs in within 20 minutes, it restarts, which hands a machine that was
told to start from the stick once back to its own system. better than walking
over with a monitor to find out it never got an address.

```bash
nix build .#rescue-iso      # on x86_64-linux, or take a run's artifact:
gh run download --name rescue-iso
```

`.github/workflows/rescue-iso.yml` builds the image and starts it in virtual
machines before anyone trusts it with a real one.

## dns

cloudflare dns lives next to the services that need it: each name is a
`cloudflare.dns` entry in the module of the service that answers it, on the
machine that serves it, and [norn](https://github.com/GustavoWidman/norn)
keeps cloudflare in line with that. two machines claiming the same name, or a
`CNAME` sharing a name with anything, fails the build.

how far norn goes is up to each server's `services.norn.mode`. `report`
only logs what it would change, `adopt` also claims the records that already
match by writing norn's mark into their comment, and `enforce` creates,
updates and deletes as well. norn runs on every switch and every 15 minutes
after. on a server, `sudo norn report` prints the plan by hand and
`sudo norn status` says how the last run went. norn tells nobody itself:
[phoebe](#phoebe) pages once a server's runs have stayed troubled, or
stopped, for half an hour (`hosts/<host>/norn/phoebe.nix`).

## phoebe

[phoebe](https://github.com/GustavoWidman/phoebe) watches the fleet: every
machine ships its metrics and logs, and the four always-on machines that serve
the coeus dashboard (oracle-1, oracle-2, lab and altar) each keep a full copy
of everything, probe every service and alert, so any one of them can be off.
`modules/common/phoebe/` turns it on everywhere with one registry,
`lib.phoebeFleet`, which every machine builds the same way from files alone,
never from another machine's configuration:

- **machines** come from each host's metadata. `address` is its tailnet IPv4
  (`tailscale ip -4`), which the others reach it at, and a desktop is never
  expected to be on. a machine without an `address` runs no phoebe until it
  gets one. `phoebe.minDiskFree` is the share of its disks that has to stay
  free (a tenth unless set, altar lives closer to full than that) and
  `phoebe.mute` names the alerts it never fires.
- **services** come from `hosts/<host>/<service>/phoebe.nix`, a plain
  attribute set next to the service's module. the directory names the
  service, and phoebe tells services apart by their machine and their name,
  so norn and derp keep one folder name on both oracles:

  ```nix
  # hosts/oracle-2/copyparty/phoebe.nix
  {
    unit = "copyparty.service";
    probes = [ { kind = "http"; target = "https://files.r3dlust.com"; } ];
  }
  ```

  `unit` pages when it fails, `probes` page when two nodes see them fail,
  `metrics = { port; path; }` gets scraped, if the service has any, and
  `heartbeat = { metric; within; }` pages when a gauge holding the last time
  the service was healthy falls more than `within` seconds behind, or goes
  missing. that's how a job that serves nothing and never fails its unit
  gets watched, like norn, whose gauge sits in a textfile listed in
  `services.phoebe.textfileDirectories`. a unit that isn't in the registry
  still shows up when it fails, just without waking anyone.

phoebe follows its `stable` branch with its own nixpkgs, since every machine
installs it: `stable` only moves to a release whose build is in the cache, so
nobody compiles it. each node keeps 90 days of metrics, up to 10 GB, and 30
days of logs. the tailnet policy has to let every machine reach every node on
3100 (loki) and every node reach every machine on 9100 and 9598 (node exporter
and vector), and the nodes reach each other on 9090, 9093, 9094 (tcp and udp)
and 9115.

`phoebe status`, `alerts`, `digest`, `logs` and `units` read all of it from a
shell on any machine, as long as that machine reaches the nodes on 9090, 9093
and 3100. `modules/dev/phoebe.nix` links the skill that teaches agents to use
them into `~/.claude/skills` and `~/.agents/skills` on the machines agents run
on.

every node also serves the app, `phoebe.r3dlust.com`: every machine and
service with its metrics, logs and alerts, installable on a phone's home
screen. like the coeus dashboard, it's public through a cloudflare tunnel every
node connects to while its own stores are ready, so any one node up is enough,
and signing in happens on the tailnet alone, at
`https://<node>.tail4a3ea.ts.net:45731`, for a device the tailnet policy grants
`r3dlust.com/cap/phoebe`.

with no node connected, the offline worker norn puts in front of the tunnel
answers with phoebe's own offline page, which lists the nodes and reloads once
one is back.

each node's alertmanager posts to its own app, which pushes every page alert to
the devices on the list. the secrets live in `modules/server/phoebe/`, which
the nodes and the admins open:

- `session-key.age`: the fleet's session keys, 64 hex digits a line
  (`openssl rand -hex 32`). the first signs, all of them check.
- `vapid.age`: the private key pushes are signed with, from
  `coeus push keygen`. the app works out the public half itself.
- `subscriptions.age`: the devices to notify, a JSON array.
- `tunnel-credentials.age`: the credentials `cloudflared tunnel create`
  wrote for the tunnel.

a device subscribes on the app's "this device" screen (on an iphone, from the
home screen app), which shows the entry to add:

```bash
agenix -e modules/server/phoebe/subscriptions.age   # paste the entry into the array
```

commit it and deploy, and the screen says notifications are on.

page alerts also go to [t3 code](https://t3.codes) on altar, where a task named
`phoebe: handle outages` starts a thread for each one. the thread looks at
everything that is firing, finds the cause and fixes what it can. for a full
disk it asks the other threads using that machine what may go. what it must
leave to me, and how far it goes when something is critical and i'm asleep, is
in the task's prompt, in t3 code's settings. turning the task off there stops it
at once, without a deploy.

phoebe watches t3 code itself too, as altar's `t3code`. while it's down no thread
starts for anything, and the push to my devices is all there is.

`modules/server/phoebe/responder-url.age` holds the task's webhook url, which is
all anyone needs to start it. t3 shows it once, when the task is made, so a new
task means a new secret:

```bash
agenix -e modules/server/phoebe/responder-url.age
```

the thread works as r3dlust over ssh, with nobody there to type a password, so
`modules/common/phoebe/responder.nix` lets r3dlust start, stop and restart units
and drop old journals on the servers without one. that goes for every program
running as r3dlust, not only the thread. rolling back and rebooting go through
`coeus rollback` and `coeus reboot`.

## mnemosyne

the agents on my machines share one memory,
[mnemosyne](https://github.com/GustavoWidman/mnemosyne). oracle-1 serves it
(`hosts/oracle-1/mnemosyne/`), and `modules/dev/mnemosyne.nix` gives every
machine agents run on `mnem`, the command they read and write it with, already
pointed there. the dashboard is `https://mnemosyne.r3dlust.com`, and the api and
mcp are at `https://mnem.r3dlust.com`.

both names are public, and who comes by them decides what is there. a machine
agents run on resolves them to oracle-1's tailnet address (`dns.hosts`), and the
server lets it in as itself. that takes a grant of `r3dlust.com/cap/mnemosyne`
in the tailnet policy, which `tag:fleet` and `autogroup:member` have, and the
runners of CI, which join the tailnet as `tag:ci`, don't. unlike
[coeus](#coeus)'s grant, this one includes the servers, so whatever runs on one
can read and write the memory.

everyone else gets a way to ask, and the tailnet answers. `sign in` on the
dashboard takes a browser to oracle-1's tailnet address and back, so it works
with tailscale on, and after that the browser reads the memory without it for a
week. claude's connector for `https://mnem.r3dlust.com/mcp/default` opens a page
that asks whether claude may read, or read and write, and only a machine on the
tailnet gets to say. `https://mnemosyne.r3dlust.com/-/access` lists whoever was
let in like that, and throws them out again.

altar copies every memory to `/var/lib/mnemosyne-backup/copies/` once an hour
(`hosts/altar/mnemosyne-backup/`) and keeps each day's last copy for 30 days.
phoebe pages when the last copy that worked is more than six hours old. a copy
goes back into an empty server with `mnem init` and `mnem import <copy>`.

## idunn

apps sideloaded with a free apple id stop opening after seven days.
[idunn](https://github.com/GustavoWidman/idunn) gives the ones on my phone their
seven days back every night, from lab (`hosts/lab/idunn/`), over the tailnet, so
it works from any wi-fi the phone is on. the dashboard is
`https://lab.tail4a3ea.ts.net:45736`, and it's also where apple's password and
code go when apple wants them again, about once a year. the phone gets a
notification then, or when something has been failing.

the pairing that makes the phone trust lab is `pairing.age`. when the phone
forgets it, pairing again from the dashboard takes its place on lab, and the file
only matters to a lab that starts from nothing.

## bifrost

`bifrost open 3000` on any machine makes its port 3000 public at
`https://<name>.bifrost.r3dlust.com` for two days. `--for ever` keeps it there
until somebody closes it. it's how agents show me what they built, and
[bifrost](https://github.com/GustavoWidman/bifrost)'s readme has the rest of the
command.

oracle-1 keeps the bridges (`hosts/oracle-1/bifrost/`). its upstreamer holds the
wildcard certificates and hands every name under them to bifrost, which carries
the request over the tailnet to the machine that opened it. only `tag:fleet` may
open bridges.

`--tailscale` keeps a bridge to the tailnet. its address is under
`tailnet.bifrost.r3dlust.com`, which resolves to oracle-1's tailnet address, so
there's nothing to reach from anywhere else.

`modules/common/bifrost.nix` puts the command on every machine, and
`modules/dev/bifrost.nix` links the skill that comes with it into
`~/.claude/skills` and `~/.agents/skills` on the ones agents run on.

## custom flakes

this repository pulls in a bunch of project and tool flakes directly from
github, including `coeus`, `norn`, `phoebe`, `mnemosyne`, `heimdall`, `rocky-bot`,
`portfolio`, `oxi`, `niks3`, `kache`, `taproot`, `copyparty`, `upstreamer`, and a custom
autobuild of `zed`. each one's module is imported only
by the machine that runs it; `lib/system.nix` lists the few every machine gets,
and `modules/server/upstreamer.nix` gives every server upstreamer, the reverse
proxy in front of all their sites.

nix builds what it needs, caches what it can, and still occasionally finds a way
to make me stare at a terminal for 40 minutes. tradition matters.

---

don't copy my code blindly. you will break your machine. read it, understand it,
and steal the parts that don't suck.
