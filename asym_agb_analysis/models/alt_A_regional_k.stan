
functions {
  real partial_sum_lpmf(array[] int slice_obs,
                        int start, int end,
                        vector AGB, vector TopHt, vector RD,
                        array[] int plot_id, array[] int fortype_id, array[] int eco_id,
                        real a0, real a1, real k0, real sigma,
                        vector b_fortype, vector b_eco, vector b_plot,
                        vector dk_eco) {
    real lp = 0;
    for (n in start:end) {
      real Asym = a0 + b_fortype[fortype_id[n]] + b_eco[eco_id[n]]
                  + b_plot[plot_id[n]] + a1 * RD[n];
      real k_local = k0 + dk_eco[eco_id[n]];
      // Ensure k stays positive (meter-scale)
      real k_pos = fmax(k_local, 0.001);
      real mu = Asym * (1 - exp(-k_pos * TopHt[n]));
      lp += normal_lpdf(AGB[n] | mu, sigma);
    }
    return lp;
  }
}
data {
  int<lower=0> N;
  int<lower=0> J;
  int<lower=0> K;
  int<lower=0> E;
  array[N] int<lower=1,upper=J> plot_id;
  array[N] int<lower=1,upper=K> fortype_id;
  array[N] int<lower=1,upper=E> eco_id;
  vector[N] AGB;
  vector[N] TopHt;
  vector[N] RD;
  int<lower=1> grainsize;
}
parameters {
  real<lower=0.5, upper=10.0> a0;
  real<lower=0, upper=5.0> a1;
  real<lower=0.005, upper=0.50> k0;       // global mean rate (meter-scale)
  real<lower=0> sigma;
  real<lower=0, upper=3.0> sigma_fortype;
  real<lower=0, upper=3.0> sigma_eco;
  real<lower=0, upper=3.0> sigma_plot;
  real<lower=0, upper=0.10> sigma_k_eco;  // SD of k across ecoregions (meter-scale)
  vector[K] z_fortype;
  vector[E] z_eco;
  vector[J] z_plot;
  vector[E] z_k_eco;                       // standardized k deviations
}
transformed parameters {
  vector[K] b_fortype = sigma_fortype * z_fortype;
  vector[E] b_eco = sigma_eco * z_eco;
  vector[J] b_plot = sigma_plot * z_plot;
  vector[E] dk_eco = sigma_k_eco * z_k_eco;
}
model {
  a0 ~ normal(3.0, 1.5);
  a1 ~ normal(1.5, 1.0);
  k0 ~ normal(0.06, 0.04);    // meter-scale
  sigma ~ exponential(3.0);
  sigma_fortype ~ exponential(3.0);
  sigma_eco ~ exponential(3.0);
  sigma_plot ~ exponential(3.0);
  sigma_k_eco ~ exponential(20.0);  // tight prior on k variation (mean 0.05)

  z_fortype ~ std_normal();
  z_eco ~ std_normal();
  z_plot ~ std_normal();
  z_k_eco ~ std_normal();

  array[N] int seq_obs;
  for (n in 1:N) seq_obs[n] = n;

  target += reduce_sum(partial_sum_lpmf, seq_obs, grainsize,
                       AGB, TopHt, RD, plot_id, fortype_id, eco_id,
                       a0, a1, k0, sigma, b_fortype, b_eco, b_plot, dk_eco);
}
generated quantities {
  vector[J] Asym_plot;
  for (j in 1:J) {
    Asym_plot[j] = a0 + b_plot[j];
  }
  vector[E] k_eco;
  for (e in 1:E) {
    k_eco[e] = k0 + dk_eco[e];
  }
}

