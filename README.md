# QOC-KbLogin: login-only Knowledge Base for Zammad

A [Zammad](https://zammad.org) package that makes the knowledge base readable by **logged-in users only**.

Out of the box, Zammad's knowledge base has two kinds of visible answers:

- **Public** answers are on the public help site (`/help`) for anyone on the internet, with no login.
- **Internal** answers are visible inside the Zammad app to users with knowledge base reader access. On `/help`, only knowledge base *editors* can see them. Everyone else gets a 404.

Zammad has no setting for "visible to every logged-in user, on `/help`, and to nobody else". That's what an internal or company-only knowledge base needs, and this package adds it: mark answers **Public**, and the package keeps them behind the login page.

## What it does

| Request without a session | Zammad default | With this package |
|---|---|---|
| `/help/**`: help pages, tag pages, RSS feeds | Public answers served | Redirect to `/#login` |
| `POST /api/v1/knowledge_bases/search` | Public answers returned | `401 Unauthorized` |
| `/api/v1/attachments/:id` for a KB answer | Served if the answer is public | Denied |
| GraphQL KB queries, REST answer / category / feed endpoints | Already require login | Unchanged |

Once a user is logged in, nothing changes: Zammad's own visibility rules and category permissions still decide what each user sees.

## How it works

The package installs one Rails initializer, `config/initializers/qoc_kb_login.rb`. When Zammad starts, it:

1. Prepends a check to `KnowledgeBase::AnswerPolicy#show?` / `#show_public?` and `KnowledgeBase::CategoryPolicy#show_public?` that denies access when there is no user. Every code path that asks these policies is covered, including attachment downloads.
2. Adds a `before_action` to the public help site controllers (categories, answers, tags, feeds). It redirects visitors without an active session to the login page. Editors' preview links keep working, because the check runs after Zammad's preview-token check.
3. Adds a `before_action` to the KB search API that answers `401` without an active session.

The first step alone isn't enough: the `/help` pages and the search API read published answers straight from the database without asking the policies. That's why steps 2 and 3 are needed.

## Requirements

- Zammad **7.3.1**. That's the version this package was written and checked against. See [Upgrading Zammad](#upgrading-zammad) before using it with any other version.
- Admin access to Zammad, and shell access to restart it.

## Installation

1. Download `QOC-KbLogin-<version>.zpm` from the [latest release](https://github.com/qofclubs/zammad-knowledgebase-internal-only/releases/latest), or build it yourself with `./build.py` (Python 3, standard library only).
2. In Zammad, go to **Admin > System > Packages** and upload the `.zpm`.
3. Restart Zammad so the initializer loads. On a package (deb/rpm) install:
   ```bash
   sudo systemctl restart zammad
   ```
4. Check from a machine that isn't logged in to Zammad:
   ```bash
   BASE=https://zammad.example.com ./smoke-test.sh
   ```
   Every line must start with `ok`. You can also pass an answer path and the id of an attachment on a KB answer:
   ```bash
   BASE=https://zammad.example.com ./smoke-test.sh /help/en-us/12-some-category/66-some-answer 1234
   ```
5. Set the answers your users should read to **Public**.

**Do these steps in this order.** If answers are Public before the package is installed and Zammad has restarted, they're open to the internet.

## Uninstalling

Uninstall the package in **Admin > System > Packages**, then restart Zammad. **Every Public answer is then visible to anyone again.** Set those answers to Internal or Draft before you uninstall.

## Limitations

- **Users land on the dashboard after login, not on the article.** Zammad's login (including third-party logins such as Google) always returns to `/#`, so the link the user opened is lost. Keeping it would mean overriding Zammad's login flow, which this package doesn't do.
- **All-or-nothing.** Every logged-in user can read every Public answer, including Customer accounts. If customers can log in to your Zammad, they'll see the knowledge base too. Use category permissions or Internal answers for anything that needs to be narrower.
- **Logged-in users who can't see an answer still get a 404.** The redirect only applies to visitors without a session.
- **RSS readers lose access to the public feeds.** They don't send a Zammad session. Zammad's internal feeds work with personal feed tokens, but those are separate from this package.
- **Search engines can no longer index the knowledge base.** That's intended.
- **It changes Zammad's internal classes.** It isn't a supported Zammad extension point. See below.

## Upgrading Zammad

This package changes Zammad's internal classes and controllers, so a Zammad release can quietly change what it covers. For example, a new route might serve KB content, or a class or method might be renamed. After **every** Zammad upgrade:

1. Check that **QOC-KbLogin** is still listed as installed under **Admin > System > Packages**. Reinstall it if not.
2. Check the Zammad log for errors that mention `qoc_kb_login.rb` at startup. If a class it patches no longer exists, Zammad will fail to start. Uninstall the package to recover.
3. Run `./smoke-test.sh` again. Do this before you rely on the package, not after.
4. If the upgrade moves Zammad past the tested version, compare these files with the previous release. They're the ones that decide who can read KB content:
   - `config/routes/knowledge_base.rb`
   - `app/controllers/knowledge_base/public/*.rb`
   - `app/controllers/knowledge_base/search_controller.rb`
   - `app/policies/knowledge_base/*.rb`
   - `app/policies/controllers/attachments_controller_policy.rb`
   - `app/graphql/gql/queries/knowledge_base*` (look for `allow_public_access!`)

## Repository layout

| Path | Purpose |
|---|---|
| `src/config/initializers/qoc_kb_login.rb` | The package code, installed into Zammad's root |
| `QOC-KbLogin.szpm` | Package manifest: name, version, files |
| `build.py` | Builds the installable `.zpm` from the manifest and `src/` |
| `smoke-test.sh` | Checks a live Zammad from outside, without logging in |
| `.github/workflows/release.yml` | Builds the `.zpm` and publishes the GitHub release when a version tag is pushed |

## Releasing

1. Bump `version` in `QOC-KbLogin.szpm` and commit. Zammad refuses to install a version that's the same as, or older than, the one already installed.
2. Tag the commit with the same version, without a `v` prefix, and push the tag:
   ```bash
   git tag -a 1.0.1 -m "1.0.1"
   git push origin 1.0.1
   ```
3. The Release workflow checks that the tag matches the version, builds `QOC-KbLogin-<version>.zpm`, and publishes a GitHub release with the file attached and notes generated from the commits.

## Security

This package is a defence on top of Zammad, not a replacement for keeping sensitive content out of Public answers. If you find a way to read KB content without logging in while it's installed, please report it privately to the maintainers, not in a public issue.

## License

[MIT](LICENSE.md)
