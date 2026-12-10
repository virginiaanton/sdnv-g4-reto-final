# Convenciones de ramas y commits

[Volver al plan](../plan.md) · Historia: [US-00](../historias/persona-b.md#us-00)

## Ramas

`main` siempre tiene que desplegar sin errores. Nadie trabaja directamente en `main`.

Una rama por historia, creada desde `main` actualizado:

```
us-<NN>-<descripcion-corta>
```

Ejemplos: `us-10-gnmi-isp`, `us-15-programa-p4`, `us-21-configurador-qos`.

Todo en minúsculas, separado por guiones, sin tildes ni ñ.

```shell
git switch main
git pull
git switch -c us-10-gnmi-isp
```

Excepción: la rama `plan-b-wan-ovs` (US-11) se queda como copia de seguridad y no se integra.

## Commits

Formato:

```
US-<NN>: <qué se hizo, en presente>
```

Ejemplos:

```
US-10: configura las direcciones de isp1 por gNMI
US-15: añade la tabla sdwan_fwd con contador directo
US-21: comprueba las respuestas de Ryu con jq
```

- Commits pequeños y que funcionen solos.
- Antes de cada commit con cambios de Terraform: `terraform fmt -recursive` y `terraform validate`.
- Revisar `git status` antes de cada commit: ningún `*.tfstate`, `.terraform/` ni `p4/build/`.

## Integración en main

1. `git push` de la rama y abrir un Pull Request hacia `main` con el título `US-<NN> · <título de la historia>`.
2. En la descripción, copiar las **Pruebas** de la historia y marcar las que se han hecho.
3. Lo revisa y lo integra la otra persona. Nadie integra su propio PR; si la otra lleva más de 2 horas sin poder mirarlo, se integra y se le avisa.
4. *Squash and merge* y borrar la rama.
5. Marcar la historia como hecha: `python3 scripts/us-done.py <NN>`.

## Capturas y evidencias

Salidas de comandos en `docs/capturas/us-<NN>-<qué>.txt` y capturas de pantalla en `docs/capturas/us-<NN>-<qué>.png`. Son la base de la memoria.
