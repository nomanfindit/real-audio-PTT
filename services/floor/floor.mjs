// SPDX-License-Identifier: Apache-2.0
import { performance } from 'node:perf_hooks';

// Single-room, single-process authority. Never grant the next speaker until
// the SFU acknowledges revocation of the previous publisher.
export class Floor {
  constructor({ permission, nextEpoch, now = () => performance.now(), leaseMs = 5000 }) {
    Object.assign(this, { permission, nextEpoch, now, leaseMs });
    this.grant = null;
    this.tail = Promise.resolve();
  }
  serial(fn) {
    const result = this.tail.then(fn);
    this.tail = result.catch(() => {});
    return result;
  }
  async revoke() {
    if (!this.grant) return;
    // Retain the grant on error, blocking all new holders (fail closed).
    await this.permission(this.grant.identity, false);
    this.grant = null;
  }
  expire() {
    return this.serial(async () => {
      if (this.grant && this.now() >= this.grant.deadline) await this.revoke();
    });
  }
  acquire(identity, requestId, budgetMs = 1000) {
    const requestDeadline = this.now() + budgetMs;
    return this.serial(async () => {
      if (this.now() >= requestDeadline) throw Object.assign(new Error('Floor request deadline expired'), { status: 408 });
      if (this.grant && this.now() >= this.grant.deadline) await this.revoke();
      if (this.grant) {
        if (this.grant.identity === identity && this.grant.requestId === requestId) return this.publicGrant();
        throw Object.assign(new Error('Floor busy'), { status: 409 });
      }
      const epoch = this.nextEpoch();
      // Start the lease before the RPC so a slow grant cannot extend its life.
      this.grant = { identity, requestId, epoch, deadline: this.now() + this.leaseMs };
      try {
        await this.permission(identity, true);
        if (this.now() >= requestDeadline || this.now() >= this.grant.deadline) {
          await this.revoke();
          throw Object.assign(new Error('Grant deadline exceeded'), { status: 408 });
        }
      } catch (e) {
        // An RPC failure may have applied server-side. Revoke before clearing.
        await this.revoke();
        throw e;
      }
      return this.publicGrant();
    });
  }
  release(identity, epoch) {
    return this.serial(async () => {
      if (this.grant?.identity === identity && this.grant.epoch === epoch) await this.revoke();
    });
  }
  publicGrant() {
    if (!this.grant) return null;
    const { identity, epoch, requestId, deadline } = this.grant;
    return { identity, epoch, requestId, remainingMs: Math.max(0, deadline - this.now()) };
  }
}
