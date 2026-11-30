# Despliegue (etapa 9)

Cómo los repos TWA pasan de su `ci.yml` propio a `java-ci.yml`: catalog como piloto y después el resto, de a un repo
por vez. Los controles nuevos entran en `warn`; pasan a `block` en cada repo según la
[política de severidades](politica-de-severidades.md#reglas).

## Orden

Los diez repos usan `java-ci.yml` en `main` desde el 2026-11-30. La versión de la tabla es la de la adopción: después la
sube Renovate con un PR en cada repo (`v0.2.8` el 2026-11-30).

| # | Repo | Tipo | Estado | Notas |
|---|---|---|---|---|
| 1 | twa-flights-catalog | service | **En `main` con `v0.2.4`** (2026-11-29), todo en `warn` | Ver [el piloto](#el-piloto-catalog) |
| 2 | twa-flights-exchange-rates | service | **En `main` con `v0.2.4`** (2026-11-29), todo en `warn` | `amount` y `rate` como `number` en los requests: API-02 queda en `warn`. Ver [exchange-rates](#exchange-rates) |
| 3 | twa-flights-provider-alpha / -beta | service | **En `main` con `v0.2.4`** (2026-11-29), todo en `warn` | Implementan `twa-flights-provider-contract`: misma configuración en los dos. Ver [proveedores](#proveedores-alpha-y-beta) |
| 4 | twa-flights-search | service | **En `main` con `v0.2.5`**, todo en `warn` | Ver [search](#search) |
| 5 | twa-flights-reservations | service | **En `main` con `v0.2.5`**, todo en `warn` | `X-Client-Id` duplicado y operaciones sin descripción en la spec: avisos de API-02. Ver [reservations](#reservations) |
| 6 | twa-flights-provider-contract, twa-layered-rules, twa-hexagonal-rules | library | **En `main` con `v0.2.7`**, todo en `warn` | Sin imagen ni spec: `DKR-*` y `API-*` no aplican. Pasan a Java 25. Ver [librerías](#librerías) |

Un repo empieza cuando el anterior tuvo al menos un push a `main` con el workflow nuevo y su `twa-standards` en verde.

## Qué hace falta en cada repo

En un PR del repo:

1. `.github/workflows/ci.yml` que llama a `java-ci.yml` ([uso](uso.md#2-githubworkflowsciyml)), con
   `maven-args` si es multi-módulo. Sin `artifact-name`: el jar no lo baja nadie y llena la cuota de artifacts
   ([reportes](reportes.md#artifacts-y-cuota)).
2. `.twa-standards.yml` con lo que cambia respecto de los defaults. Con la cobertura medida, `TST-01.minLineCoverage`
   unos puntos abajo de lo que mide (así avisa si baja), nunca abajo del default.
3. `renovate.json` con el preset y sin `.github/dependabot.yml` ([dependencias](dependencias.md)).
4. La línea de `karate.write` en su `openapi.feature` ([openapi](openapi.md#api-01-exportar-la-spec)).
5. Lo que los controles encuentren y sea barato de arreglar en el mismo PR; el resto queda en `warn` y se anota en la
   tabla de arriba.
6. README y `CLAUDE.md` del repo: qué corre el CI y qué check mirar.

En la configuración del repo (la hace quien administra el repo, no un PR):

* **Secrets:** `PACKAGES_TOKEN` (ya está en los servicios). `RENOVATE_TOKEN` es de este repo y tiene que tener acceso
  al repo nuevo.
* **Code security:** Dependency graph y Dependabot alerts activados (no las version updates).
* **Branch protection de `main`:** hoy no se configura, ver [sin protección de rama](#sin-protección-de-rama).
* Etiqueta `api-breaking-change` creada (la usa API-03 para aprobar un cambio incompatible).

En este repo: agregar el repo a [config/report.yml](../config/report.yml) si no está, y actualizar la tabla de
arriba.

## Sin protección de rama

Los servicios son repos privados de una cuenta en el plan Free de GitHub, que no tiene protección de ramas ni rulesets
para repos privados (la API responde `403 Upgrade to GitHub Pro or make this repository public`). Decisión del
2026-11-29: seguir así, sin pasar a GitHub Pro ni hacer públicos los repos.

Qué implica:

* `ci / twa-standards` es **informativo**: marca el PR en rojo o en verde, pero GitHub no impide mergearlo. Un control
  en `block` frena el merge solo si quien mergea respeta el check: **no se mergea un PR con `ci / twa-standards` en
  rojo**, y si un control en `block` está mal, se baja su severidad en `.twa-standards.yml` con `reason`, en un PR
  aparte.
* Los checks del `ci.yml` viejo (`Code style`, `Build and test`) no estaban exigidos, así que no hay nada que sacar.
* El automerge de Renovate (patches de terceros, [dependencias](dependencias.md)) no tiene un check requerido que lo
  frene. Por eso el preset usa `platformAutomerge: false`: mergea Renovate, solo con todos los checks del PR en verde,
  incluido `ci / Renovate automerge` ([dependencias](dependencias.md)). Está **a validar** con el primer patch que
  llegue a un servicio. Si mergea con el CI en rojo, se apaga el automerge en esos repos.
* Pasar a GitHub Pro (o hacer públicos los repos) habilita la protección: entonces se requiere `ci / twa-standards`,
  PR antes de mergear y la rama al día, después del primer PR en verde con el workflow nuevo para ver el nombre exacto
  del check. Pro también sube la cuota de artifacts de 500 MB a 1 GB ([reportes](reportes.md#artifacts-y-cuota)).

## CODEOWNERS

CODEOWNERS no se agrega todavía: con un solo mantenedor, exigir la revisión del dueño impide mergear los PRs propios.
Cuando haya más de una persona, `.twa-standards.yml` y `.github/workflows/` pasan a tener dueño en cada repo, para que
bajar una severidad lo revise alguien más (**a validar**).

## Qué versión usar

El último release (`v0.1.0` en adelante), fijado por el SHA de su tag con la versión en el comentario
([uso](uso.md#2-githubworkflowsciyml)); `standards-ref` no se pasa. Renovate abre el PR de cada release nuevo.

## El piloto: catalog

Medido en local el 2026-11-27, con los scripts de este repo sobre la rama del piloto (los de seguridad y Docker, en
las etapas 4 y 6):

| Control | Resultado | Qué se hizo |
|---|---|---|
| `BLD-01`, `BLD-02` | ✅ | — |
| `BLD-03` | ⚠️ → ✅ | No tenía enforcer: se agregó `requireJavaVersion` (`[${java.version},)`) y `requireMavenVersion` (`[3.9,)`) |
| `BLD-04` | ✅ | — |
| `TST-01` | ✅ 84,98 % | `minLineCoverage: 80` en `.twa-standards.yml` |
| `TST-02` | ✅ | Sin línea de base hasta el primer push a `main` |
| `ARC-01`, `ARC-02` | ✅ 76 reglas | — |
| `SEC-01` a `SEC-05` | ✅ | Ver [seguridad](seguridad.md#qué-dio-sobre-los-repos-2026-11-27) |
| `API-01` | ✅ | `karate.write` en `openapi.feature` |
| `API-02` | ⚠️ → ✅ | `info.license` tenía `url` e `identifier` (en OpenAPI 3.1 se excluyen): se sacó `identifier`. Quedan 238 avisos de ejemplos (`instance` sin formato `uri-reference`, entre otros) |
| `API-03` | ✅ | Sin línea de base hasta el primer push a `main` |
| `DKR-01` a `DKR-04` | ✅ | Ver [docker](docker.md) |
| `DEP-01` | ✅ | `renovate.json` |
| `WFL-01` | ✅ | `ci.yml` pasa actionlint y zizmor sin hallazgos |

Mergeado en `main` el 2026-11-29, con `v0.2.4`. Lo que el piloto encontró en este repo: el token de release-please
([versionado](versionado.md)), la cuota de artifacts de la cuenta (retenciones más cortas, uploads que no frenan el
CI, y el jar que dejó de subirse) y el resumen que fallaba cuando no llegaba ningún resultado (`v0.2.4`).

Falta: la configuración del repo de arriba y dos semanas (o 10 PRs) en `warn` antes de proponer qué pasa a `block`.

## exchange-rates

Medido en local el 2026-11-29 sin Docker: no corrieron los tests de integración (Testcontainers) ni los controles de
seguridad y de imagen, que miden el PR en GitHub.

| Control | Resultado | Qué se hizo |
|---|---|---|
| `BLD-01`, `BLD-02` | ✅ (sin integración) | 139 tests unitarios |
| `BLD-03` | ✅ | Ya tenía el enforcer con `requireJavaVersion` y `requireMavenVersion` |
| `BLD-04` | ✅ | — |
| `TST-01` | **a medir en el PR** | Solo unitarios: 85,9 % el loader y 43,8 % el servicio, que se cubre sobre todo con Karate. Queda el default (60) hasta ver la cobertura con integración |
| `ARC-01`, `ARC-02` | ✅ 76 reglas | — |
| `API-01` | ✅ | `karate.write` en `openapi.feature` |
| `API-02` | ✅ (sin errores) | Daba 2 errores de `twa-amount-as-string`: `ConversionRequest.amount` y `ManualRateRequest.rate` eran `number`. Se declararon como string en la spec: el servicio ya aceptaba los dos (`BigDecimal`) y los consumidores ya mandaban string (el smoke de twa-platform y el experimento e6 de twa-data; search no usa `/conversions`). oasdiff lo marca incompatible: el PR lleva `api-breaking-change`. Quedan 2 avisos de ejemplos |
| `DEP-01` | ✅ | `renovate.json`; no tenía Dependabot |
| `WFL-01` | ✅ | actionlint y zizmor sin hallazgos |

La spec para API-02 salió de levantar el servicio sin MongoDB (`MONGO_URL` a un puerto cerrado y sin
`auto-index-creation`): `/v3/api-docs` no lee la base.

Mergeado en `main` el 2026-11-29. La tabla de `twa-standards` del PR salió sin resultados (la cuota de artifacts no
dejó subir ninguno). En el CI de `main`, TST-01 midió 95,25 % con unitarios e integración: `minLineCoverage: 90`. El
`BLD-03` apagado de la tabla del PR era un error de `read-config.sh`, que apagaba al azar los controles de servicios y
librerías (`grep -q` en un pipe con `pipefail`): corregido en `v0.2.10`.

## Proveedores (alpha y beta)

Los dos repos tienen la misma forma (un módulo, el contrato de `twa-flights-provider-contract`, Microcks para la
aerolínea simulada) y recibieron los mismos cambios. Medido en local el 2026-11-29 sin Docker, como exchange-rates.

| Control | alpha | beta | Qué se hizo |
|---|---|---|---|
| `BLD-01`, `BLD-02` | ✅ 89 tests | ✅ 81 tests | Solo unitarios: los de integración (Karate y `UpstreamContractIT` contra Microcks) necesitan Docker |
| `BLD-03` | ✅ | ✅ | Ya tenían el enforcer |
| `BLD-04` | ✅ | ✅ | — |
| `TST-01` | **a medir en el PR** | **a medir en el PR** | Solo unitarios: 43,0 % y 42,8 %. Queda el default (60) |
| `ARC-01`, `ARC-02` | ✅ 37 reglas | ✅ 37 reglas | — |
| `API-01` | ✅ | ✅ | `karate.write` en `openapi.feature` |
| `API-02` | ✅ | ✅ | Sin errores; 9 avisos en cada uno (4 operaciones sin `description` y 5 ejemplos que no cumplen su schema) |
| `DEP-01` | ✅ | ✅ | `renovate.json`; no tenían Dependabot |
| `WFL-01` | ✅ | ✅ | actionlint y zizmor sin hallazgos |

Además se borró `.github/maven-settings.sh` de cada repo: el `settings.xml` con los servers de GitHub Packages
(`github-twa-flights-provider-contract` y `github-twa-layered-rules`) lo arma `scripts/maven-settings.sh` de este
repo, también para el build de la imagen. La spec salió de levantar el jar: el proveedor arranca sin la aerolínea.

Mergeados en `main` el 2026-11-29. En el CI de `main`, TST-01 midió 93,28 % (alpha) y 92,98 % (beta) con unitarios e
integración: `minLineCoverage: 88` en los dos.

## search

Misma forma que los proveedores (usa su contrato, `.github/maven-settings.sh` propio, el enforcer ya configurado) y
los mismos cambios. Es el primero fijado a `v0.2.5`, que solo cambia documentación respecto de `v0.2.4`. Medido en
local el 2026-11-29 sin Docker:

| Control | Resultado | Qué se hizo |
|---|---|---|
| `BLD-01`, `BLD-02` | ✅ (sin integración) | 100 tests unitarios |
| `BLD-03` | ✅ | Ya tenía el enforcer |
| `BLD-04` | ✅ | — |
| `TST-01` | **a medir en el PR** | Solo unitarios: 47,1 %. Queda el default (60) |
| `ARC-01`, `ARC-02` | ✅ 39 reglas | — |
| `API-01` | ✅ | `karate.write` en `openapi.feature` |
| `API-02` | ✅ | Sin errores; 2 avisos de ejemplos que no cumplen su schema |
| `DEP-01` | ✅ | `renovate.json`; no tenía Dependabot |
| `WFL-01` | ✅ | actionlint y zizmor sin hallazgos |

La spec salió de levantar el servicio sin MongoDB, como en exchange-rates.

Mergeado en `main` el 2026-11-30. En esa corrida TST-01 quedó apagado por el error de `read-config.sh` (ver
[exchange-rates](#exchange-rates)): `minLineCoverage` sigue en el default hasta medirlo.

## reservations

Misma forma que search y los mismos cambios, fijado a `v0.2.5`. Medido en local el 2026-11-29 sin Docker:

| Control | Resultado | Qué se hizo |
|---|---|---|
| `BLD-01`, `BLD-02` | ✅ (sin integración) | 144 tests unitarios |
| `BLD-03` | ✅ | Ya tenía el enforcer |
| `BLD-04` | ✅ | — |
| `TST-01` | **a medir en el PR** | Solo unitarios: 53,0 %. Queda el default (60) |
| `ARC-01`, `ARC-02` | ✅ 39 reglas | — |
| `API-01` | ✅ | `karate.write` en `openapi.feature` |
| `API-02` | ✅ | Sin errores; 16 avisos: 5 parámetros repetidos (`X-Client-Id`, `operation-parameters`), 5 respuestas sin ejemplo (`twa-response-examples`, las del histórico), 3 operaciones sin `description` y 3 ejemplos que no cumplen su schema |
| `DEP-01` | ✅ | `renovate.json`; no tenía Dependabot |
| `WFL-01` | ✅ | actionlint y zizmor sin hallazgos |

La spec salió de levantar el servicio sin MongoDB, como en exchange-rates y search.

Mergeado en `main` el 2026-11-30. En `main`, SEC-01 (en `block`) marcó las claves de desarrollo del cifrado de datos
personales: son falsos positivos (el servicio no arranca con ellas en stg ni en prd) y se suprimieron en
`.gitleaksignore`, cada una con su razón. TST-01 midió 92,89 %: `minLineCoverage: 88`.

## Librerías

`twa-flights-provider-contract`, `twa-layered-rules` y `twa-hexagonal-rules`, con `type: library`: sin imagen, spec ni
reglas de arquitectura. Fijadas a `v0.2.7`.

**Pasan a Java 25.** Compilaban para 17 (contract) y 11 (las reglas, con los tests en 17) y probaban con JDK 17, 21 y
25. `java-ci.yml` construye con el JDK del campo `java`, que tiene que ser el `maven.compiler.release` del pom (BLD-03):
con `"11"` los tests de las reglas no compilan, y el `.mvn/jvm.config` de las tres solo arranca con JDK 24 o más. Como
los seis servicios ya están en 25, las tres compilan para 25 y se construyen con JDK 25; se pierde la matriz de JDKs.
Es un cambio incompatible para quien las use con Java anterior: el próximo release de cada una sube la versión menor
(contract `0.6.0`, las reglas `0.2.0`; en `0.x` la menor marca lo incompatible). `release.yml` publica con JDK 25 (las
reglas usaban 21).

Medido en local sin Docker (los tests no lo necesitan):

| Control | contract | layered-rules | hexagonal-rules | Qué se hizo |
|---|---|---|---|---|
| `BLD-01` | off → ✅ | off → ✅ | off → ✅ | No tenían Spotless: arrancaron con `severity: off` (con `reason` y `until`). Se agregó después, con el mismo formato que los servicios (palantir-java-format), en un PR aparte que reformateó todo el código |
| `BLD-02` | ✅ 12 tests | ✅ 147 tests | ✅ 248 tests | — |
| `BLD-03` | ⚠️ → ✅ | ⚠️ → ✅ | ⚠️ → ✅ | No tenían enforcer: `requireJavaVersion` (`[${maven.compiler.release},)`) y `requireMavenVersion` (`[3.9,)`) |
| `BLD-04` | ✅ | ✅ | ✅ | — |
| `TST-01` | ✅ 96,8 % | ✅ 99,6 % | ✅ 97,2 % | `minLineCoverage` en 90, 95 y 90 |
| `DEP-01` | ✅ | ✅ | ✅ | `renovate.json`; las reglas tenían Dependabot (Maven y Actions, semanal): se borró `.github/dependabot.yml` |
| `WFL-01` | ⚠️ → ✅ | ⚠️ → ✅ | ⚠️ → ✅ | `release.yml` tenía las actions por tag y el checkout con credenciales: fijadas por SHA y `persist-credentials: false` |

Sin `PACKAGES_TOKEN`: no usan otras librerías TWA de GitHub Packages. Los controles de seguridad corren en el PR.
