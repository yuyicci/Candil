# Candil

Ayudante de mesa para Android: lleva los personajes, tira los dados, guía la aventura y conecta los móviles de la mesa por wifi. En español, sin anuncios, sin cuentas y sin internet. Compatible con quinta edición.

![Portada](docs/portada.png) ![Personaje](docs/personaje.png) ![Combate](docs/combate.png) ![Mapa](docs/mapa.png)

## Qué trae

- **Personajes** de nivel 1 a 20: 12 clases y 9 razas, subida de nivel guiada, equipo, magia, foto propia y hoja para imprimir.
- **Dados** animados, con ventaja, críticos y tiradas de grupo.
- **Para quien dirige:** iniciativa y daño, 317 criaturas, 319 conjuros, 240 objetos mágicos, mapas con niebla, notas y una guía para llevar bien la sesión.
- **Una aventura completa**, *El candil de Vadogrís*, para cuatro personajes de nivel 1 a 3.
- **Varios móviles:** quien dirige abre la mesa y los demás entran por el mismo wifi. Cada cambio de un jugador se puede deshacer.

## Instalar

Descarga `candil.apk` de la sección *Releases*, ábrelo en el móvil y permite instalar apps de ese origen. Pide Android de 64 bits. Al instalar una versión nueva encima se conserva todo.

## Abrir el proyecto

Hace falta [Godot 4.8](https://godotengine.org).

```bash
godot --path .              # abrir la app en el ordenador
bash tests/all.sh           # todas las pruebas
bash tools/export_apk.sh    # build/candil.apk (necesita el SDK de Android y las plantillas de Godot)
```

`export_apk.sh` crea la primera vez una clave de firma en `~/.local/share/candil`. Guárdala: sin ella no se puede actualizar la app ya instalada. Nunca la subas al repositorio.

| Carpeta | Contenido |
|---|---|
| `src/` | Código: reglas (`core/`), piezas (`ui/`) y pantallas (`screens/`) |
| `data/` | Reglas, aventura, consejos y dibujos |
| `tools/` | Lo que genera los datos, los mapas, el icono y los sonidos |
| `tests/` | Pruebas de reglas, de red y de uso con toques |

Los datos de reglas salen del PDF oficial del SRD 5.1 con `python3 tools/build_srd.py SRD_CC_v5.1_ES.pdf`.

## Licencias

- **Código:** [MIT](LICENSE).
- **Aventura, mapas, consejos, trasfondos y sonidos:** originales de este proyecto, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/legalcode.es).
- **Reglas:** Esta obra incluye materiales extraídos del Documento de referencia del sistema 5.1 ("SRD 5.1") de Wizards of the Coast LLC, que está disponible en https://dnd.wizards.com/es/resources/systems-reference-document. El SRD 5.1 tiene la licencia Creative Commons Atribución/Reconocimiento 4.0 Licencia Pública Internacional, que está disponible en https://creativecommons.org/licenses/by/4.0/legalcode.es. Los textos se han reordenado y adaptado para la app.
- **Ilustraciones:** obras de dominio público. Autor, fecha y origen de cada una en [CREDITS.md](CREDITS.md).
- **Letra e iconos:** Alegreya (SIL OFL) y Lucide (ISC).
