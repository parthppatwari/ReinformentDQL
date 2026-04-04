import gymnasium as gym
from stable_baselines3 import PPO

# Create environment
env = gym.make("CartPole-v1", render_mode="human")
#env = gym.make("CartPole-v1", render_mode="rgb_array")
#env = gym.make("CartPole-v1")

# Create PPO model
model = PPO(
    policy="MlpPolicy",
    env=env,
    verbose=1,
    n_steps=2048,
    batch_size=64
)

# Train model
model.learn(total_timesteps=100000)

# Test trained model
obs, _ = env.reset()

for _ in range(1000):
    action, _ = model.predict(obs)
    obs, reward, done, truncated, info = env.step(action)
    env.render()
    
    if done or truncated:
        obs, _ = env.reset()

while(1):
    env.render()
env.close()