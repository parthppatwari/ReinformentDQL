import random as rd

# this is a simple code to demonstrate how reinforcement learning works
# here are 2 shops thats sell defferent products
# here we figure out the probability of buying goods from shop1 or shop2

# if a shop returns 1, means it give a good product
# if it returns 0, then the product is bad

# this shop give bad products 80% and good products 20% of the time
def shop1():
    
    return int(rd.randint(1,10) <= 2)

# this shop give bad products 20% and good products 80% of the time
def shop2():
    return int(rd.randint(1,10) > 2)

'''for i in range(100):
    print(shop1(),end = " ")
print("--------------------------------")
for i in range(100):
    print(shop2(),end = " ")'''


# since our bot does not know which shop is good than the other
# we need to train it or give some sample visits at each shop to buy products
# initially the probability to buy from both the shop will be 50-50
p_shop1 = 0.5
p_shop2 = 0.5
