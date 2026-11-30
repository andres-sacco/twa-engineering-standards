# Actualización de dependencias (DEP-01)

Un solo preset de Renovate ([renovate/default.json](../renovate/default.json)) define cómo se actualizan las
dependencias de todos los repos TWA, y un workflow de este repo ([renovate.yml](../.github/workflows/renovate.yml)) corre
Renovate self-hosted (open source, sin servicio externo) sobre los repos que lo adoptaron.

## Cómo lo adopta un repo

1. Un `renovate.json` en la raíz:

   ```json
   {
     "$schema": "https://docs.renovatebot.com/renovate-schema.json",
     "extends": ["github>andres-sacco/twa-engineering-standards//renovate/default"]
   }
   ```

   Lo propio del repo va abajo del `extends` (una regla más, un paquete ignorado), no una copia del preset.
2. Se borra `.github/dependabot.yml` si actualiza Maven, Actions o Docker: abriría los mismos PRs dos veces.
3. El token de Renovate (`RENOVATE_TOKEN`) tiene que llegar al repo (ver abajo).

`DEP-01` (en el job `Repository` de `java-ci.yml`) verifica los dos primeros puntos. Renovate solo procesa los repos
que tienen su `renovate.json` (`RENOVATE_REQUIRE_CONFIG=required`): no abre PRs de onboarding en todos los `twa-*`.

## Qué hace el preset

| Qué | Cómo |
|---|---|
| Cuándo | Los lunes antes de las 7 (hora de Buenos Aires), como máximo 8 PRs abiertos y 4 por hora. A cualquier hora: las librerías TWA, twa-engineering-standards y los arreglos de seguridad (alertas de vulnerabilidad de GitHub, con etiqueta `security`) |
| Antigüedad mínima | Una versión nueva de terceros espera **3 días** antes del PR: protege de un release malicioso o retirado. Sin espera: las librerías TWA, twa-engineering-standards, los arreglos de seguridad y las imágenes de Docker (no informan la fecha) |
| Grupos | `Spring Boot`; `plugins de Maven`; `dependencias de test`; `librerías TWA` (twa-layered-rules, twa-hexagonal-rules, provider-contract); `twa-engineering-standards`; `GitHub Actions` (una vez por mes); `imágenes base` |
| Versiones mayores | Necesitan aprobación en el Dependency Dashboard (un issue que Renovate mantiene en cada repo). Java 26 en las imágenes base es una decisión de arquitectura (ADR-0003) |
| Automerge | Solo **patch de terceros** e **imágenes base de los Dockerfile** (digest y patch, manager `dockerfile`), y solo con **todos** los checks del PR en verde: lo mergea Renovate, no el auto-merge de GitHub (`platformAutomerge: false`). El check `ci / Renovate automerge` pasa solo si **todos** los controles quedaron en verde, **sin avisos**: falla con cualquier hallazgo, aunque el control esté en `warn` (⚠️), o con un control que no se pudo evaluar. Un aviso que ya estaba en la rama principal también frena el automerge: hasta que se arregla o se suprime, los PRs de Renovate de ese repo se mergean a mano. Nunca las librerías TWA ni `java-ci.yml`: pueden cambiar el resultado del CI a propósito. Las imágenes de las herramientas (Gitleaks, Trivy… en `scripts/lib.sh`) y de `docker-compose` no se mergean solas. **Este repo no mergea nada solo** (su `renovate.json`): una herramienta o una action nueva cambia el CI de todos los repos |
| Fijado | Las actions y las imágenes de Docker se fijan por digest (`helpers:pinGitHubActionDigests`, `docker:pinDigests`), con la versión en el comentario |
| Versiones en scripts | Una línea `# renovate: datasource=… depName=…` antes de `VAR="x.y.z"` o `var: x.y.z` hace que Renovate la actualice (así se actualizan actionlint, JaCoCo, el enforcer, las imágenes de Docker de `scripts/lib.sh` y el commit de semgrep-rules, que va como `rama@commit` con `datasource=git-refs`) |
| Herramientas de este repo | `tools/npm/<herramienta>` (Spectral, bats, Renovate) con su `package-lock.json`, y `tools/python/<herramienta>` (check-jsonschema, zizmor, semgrep, shellcheck) con `requirements.txt` con hashes. Las de npm las actualiza el manager `npm`; las de Python, `pip-compile`, que regenera los hashes desde `requirements.in` con `uv`. El `renovate.json` de este repo habilita `pip-compile` sobre esos archivos y apaga `pip_requirements`, que no recalcula los hashes |
| Commits | `chore(deps): actualiza <dependencia> a <versión>` |

El automerge no depende de la protección de rama, que los servicios hoy no tienen
([despliegue](despliegue.md#sin-protección-de-rama)): con `platformAutomerge: false` mergea Renovate, en una de sus
corridas, y solo si todos los checks del PR terminaron en verde. Que lo haga así en un servicio está **a validar** con
el primer patch que llegue.

## Renovate self-hosted

`renovate.yml` corre cada 6 horas (y a mano desde Actions) con la versión de Renovate fijada, y recorre los
`andres-sacco/twa-*` a los que llega el token. Loguea en `warn`: este repo es público y sus logs de Actions también, y
en `info` Renovate lista los repos privados, sus dependencias y sus ramas. Para depurar, se corre a mano con
`log-level: info` o `debug` (**a validar**: mover el workflow a un repo privado). Necesita dos secrets en **este** repo:

| Secret | Qué es |
|---|---|
| `RENOVATE_TOKEN` | Token que puede leer y escribir en los repos TWA: crear ramas, abrir PRs e issues, leer las alertas de vulnerabilidad. Un fine-grained PAT con Contents, Pull requests, Issues, Workflows y Commit statuses (el check `renovate/stability-days` de la espera de 3 días) en lectura y escritura, y Dependabot alerts en lectura, sobre los repos `twa-*`; mejor, el token de una GitHub App propia |
| `PACKAGES_TOKEN` | El mismo que usa el CI: para que Renovate vea las versiones nuevas de las librerías TWA en GitHub Packages. El preset las busca siempre ahí (`registryUrls`): catalog y exchange-rates declaran ese registro solo en el perfil `architecture-rules`, que Renovate no lee |

Alternativa sin workflow: la GitHub App de Renovate (Mend), gratis. Usa el mismo preset; las librerías de GitHub
Packages necesitan un secret cifrado en el `renovate.json` (**a validar** si se prefiere a self-hosted).

## Probarlo sin abrir PRs

En la raíz de un repo, con el preset local y sin tocar GitHub:

```bash
LOG_LEVEL=debug LOG_FORMAT=json RENOVATE_CONFIG_FILE=<ruta a renovate/default.json> \
  npx --package renovate@44.236.5 -- renovate --platform=local --dry-run=lookup --require-config=ignored --onboarding=false
```

Sobre catalog (2026-11-27) agrupó `spring-boot` (4.1.2 → 4.2.0), `plugins-de-maven` (Spotless, build-helper),
`imagenes-base` (fijar los digest), MapStruct y springdoc, y dejó Mongo 7 → 9 (major, en `docker-compose-local.yml`)
esperando aprobación.

## A validar

* La zona horaria (`America/Argentina/Buenos_Aires`) y el horario de los lunes.
* GitHub App propia o PAT para `RENOVATE_TOKEN`.
