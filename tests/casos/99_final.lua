-- 99_final (sacado de run.lua en la 1.60.0)
print(string.format("RESULTADO: %d ok, %d fallos", passed, failed))
os.exit(failed == 0 and 0 or 1)

