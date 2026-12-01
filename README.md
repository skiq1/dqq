# dqq.pl

Aplikacja Rails z PostgreSQL na produkcji i SQLite w środowisku lokalnym.

## Środowisko

- Ruby 3.4.13 (RVM; wersja zapisana w `.ruby-version`)
- Bundler 4.1.0
- Node.js 26 LTS (pakiety wymagają co najmniej Node.js 24), Yarn 1.22.22

```sh
rvm use 3.4.13
bundle install
npm install --global yarn@1.22.22
yarn install --frozen-lockfile
bin/rails db:prepare
bin/dev
```

## Weryfikacja aktualizacji

```sh
bundle exec bundler-audit check --update
bin/brakeman --no-pager
yarn audit
yarn build
yarn build:css
bin/rails zeitwerk:check
RAILS_ENV=test bin/rails db:test:prepare test
bin/rails test test/system/security_test.rb
RAILS_ENV=production SECRET_KEY_BASE_DUMMY=1 bin/rails assets:precompile
docker build --pull -t dqq-app:local .
```

Test przeglądarkowy wymaga Chrome/Chromium oraz zgodnego chromedrivera.
`nodemon/minimatch` ma wymuszoną poprawioną wersję 11.0.1 lub nowszą
(CVE-2026-118764); usuń wymuszenie dopiero po aktualizacji zależności nodemon.
Bootstrap 5.3 nadal zgłasza ostrzeżenia deprecacji Sass; kompilacja przechodzi.

CI sprawdza CVE gemów i pakietów JavaScript, Brakeman, kompilację i testy.
Dependabot sprawdza codziennie Ruby, npm, GitHub Actions i obrazy bazowe.

## Docker i wdrożenie

Obraz używa Ruby 3.4.13, Debiana 13, świeżych poprawek systemowych i Node.js wyłącznie
podczas kompilacji. Narzędzia kompilacji, node_modules i gemy testowe nie trafiają
do obrazu końcowego. Konfigurację produkcyjną dostarcza `docker-compose.yml`.
PostgreSQL działa jako oddzielna usługa; obraz aplikacji zawiera bibliotekę klienta.

Bazy odświeżono ręcznie 1 grudnia 2026: Ruby `3.4.13-slim-trixie`
(publikacja 28 listopada) i Node `26-bookworm-slim` (publikacja 1 grudnia).
Dockerfile przypina ich digesty, aby kolejne kompilacje używały sprawdzonych baz.
Następne odświeżenie wymaga ręcznej zmiany digestów; samo `--pull` nie zmieni
przypiętego obrazu. Pakiety systemowe odświeżysz pełną kompilacją:

```sh
docker build --pull --no-cache -t dqq-app:local .
```

Pełna kompilacja i test uruchomienia z 1 grudnia przeszły: `/up` zwrócił HTTP 200,
a biblioteki PostgreSQL, SQLite, Nokogiri i BCrypt działały poprawnie.
Jednorazowy skan Trivy 0.76.2 z tego dnia wykazał w pakietach systemowych:
0 CRITICAL, 52 HIGH, 90 MEDIUM, 102 LOW i 10 UNKNOWN. Żadne z tych zgłoszeń
nie miało dostępnej poprawki w dystrybucji. Dodatkowe zgłoszenie LOW dotyczy
zapasowego `json` 2.9.1; kontener ładuje poprawiony `json` 3.2.0.

Przed wdrożeniem wykonaj kopię zapasową bazy PostgreSQL i wolumenu storage.
Po wdrożeniu entrypoint wykonuje `db:prepare`. Aktualizacja zależności nie dodaje
migracji aplikacji. Push do main po przejściu CI publikuje `skiq/dqq-app:latest`;
Watchtower może automatycznie wdrożyć ten obraz zgodnie z etykietą w Compose.

## Wynik audytu z 24 listopada 2026

Audyty `bundler-audit` i `yarn audit` nie wykryły podatności w zależnościach
aplikacji. Brakeman nie zgłosił ostrzeżeń. Testy obejmują paginację, wyszukiwanie
załączników, logowanie Devise, pobieranie ZIP z kontrolą uprawnień i ochronę XSS.

Trivy 0.76.2 wykazał w obrazie Debian 13 także podatności bibliotek systemowych,
dla których dystrybucja nie udostępnia jeszcze poprawionych wersji. Aktualizacja
nie oznacza więc całkowitego braku CVE. CI blokuje publikację obrazu przy
podatnościach HIGH/CRITICAL z dostępną poprawką. Pełny raport można odtworzyć:

```sh
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy:0.76.2 image --scanners vuln dqq-app:local
```

Skaner zgłasza też zapasowy, domyślny `json` 2.9.1 dostarczany przez Ruby
(CVE-2026-54696). Aplikacja jawnie wymaga i ładuje poprawiony `json` 3.2.0;
stara kopia pozostaje częścią obrazu bazowego Ruby.
