# Essen mit Claude eintragen

## Automatisch (iPhone)

1. Einmal einschalten: FORGE → Ernährung → **Essen eintragen** → **Foto an Claude** → **Einschalten** und den Zugriff auf Erinnerungen erlauben.

2. Einmal **Anleitung für Claude kopieren** und in der Claude-App einfügen.

3. Ab dann: Foto an Claude in der iPhone-App schicken. Claude legt eine Erinnerung wie `FORGE 650;35;25;70 Reis mit Rind` an (kcal;Eiweiss;Fett;Kohlenhydrate). Beim nächsten Öffnen trägt FORGE sie ein und hakt sie ab.

Nur Erinnerungen, die mit `FORGE` und den vier Zahlen beginnen, werden übernommen. Ohne die iPhone-App von Claude (z. B. im Browser) hilft der Link.

## Mit Link

1. Claude antwortet mit einem Link, der mit `forge://essen` beginnt.

2. Link antippen → FORGE öffnet sich mit den Werten. Klappt das Antippen nicht: Link kopieren → FORGE → Ernährung → **Essen eintragen** → **Einsetzen**.

3. Portion prüfen, dann **Eintragen**.

### Text für Claude (in einen neuen Chat oder ein Projekt einfügen)

> Wenn ich dir ein Foto von Essen schicke: Schätze Kalorien, Eiweiss, Kohlenhydrate und Fett pro Bestandteil
> und sag ehrlich, wie sicher du bist. Gib mir am Ende einen Link in einem Codeblock in genau diesem Format
> (Leerzeichen als %20, Umlaute URL-kodiert, Zahlen ohne Einheit, Dezimalpunkt):
>
> `forge://essen?titel=NAME&mahlzeit=frueh|mittag|abend|snack&sicher=hoch|mittel|tief&info=KURZE%20NOTIZ&item=NAME;KCAL;EIWEISS;KOHLENHYDRATE;FETT;GRAMM&item=...`
>
> Ein `item` pro Bestandteil. `mahlzeit`, `sicher`, `info` und `GRAMM` sind optional.

Beispiel:

```
forge://essen?titel=Pasta%20Bolognese&mahlzeit=abend&sicher=mittel&item=Spaghetti;440;15;86;3;150&item=Bolognese-Sauce;260;16;9;18;180
```

Hinweis: Schätzungen aus Fotos sind ungenau (oft ±20–30 %), vor allem bei Öl, Saucen und Portionsgrösse.
