# Essen mit Claude eintragen

1. Foto vom Essen an Claude schicken.

2. Claude schätzt Kalorien und Nährwerte und antwortet mit einem Link, der mit `forge://essen` beginnt.

3. Link antippen → FORGE öffnet sich mit den Werten. Klappt das Antippen nicht: Link kopieren → FORGE → Ernährung → **Essen eintragen** → **Einfügen**.

4. Portion prüfen, dann **Eintragen**.

## Text für Claude (in einen neuen Chat oder ein Projekt einfügen)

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
