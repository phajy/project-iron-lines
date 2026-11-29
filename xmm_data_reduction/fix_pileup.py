import sys

source = sys.argv[1]

index = source.find(",")
index = source[index+1:].find(",") + index + 1
index = source[index+1:].find(",") + index + 1

with open(f"{sys.argv[2]}_fix_pileup.reg", "w") as file:
    file.write(f"{source[:index+1]}5))")
