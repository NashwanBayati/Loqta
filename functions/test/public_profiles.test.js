'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { projectProfile, equalProjection } = require('../public_profiles');

test('only name, intended avatar and display counters cross public boundary', () => {
  const input = {
    name: ' Test ', profileImageUrl:'assets/ProfilBild/foto1.png',
    followerCount: 3, sellerRatingAvg: 4.5, sellerRatingCount: 2,
    email:'private@example.invalid', phoneNumber:'+9647000000000',
    homeAddress1Lat: 33.3152, homeAddress1Lng: 44.3661, showPhoneNumber: true,
    fcmToken:'private', isAdmin:true, coins:123, referralCode:'private',
    homeGovernorate1:'private', homeArea1:'private',
  };
  assert.deepEqual(projectProfile(input), {
    name:'Test', profileImageUrl:'assets/ProfilBild/foto1.png', followerCount:3,
    sellerRatingAvg:4.5, sellerRatingCount:2,
  });
});
test('reject unsafe avatars and guest/local profiles; malformed counts sanitized', () => {
  assert.equal(projectProfile({authProvider:'guest'}), null);
  assert.equal(projectProfile({authProvider:'local'}), null);
  const actual = projectProfile({profileImageUrl:'file:///private', followerCount:-1,
    sellerRatingAvg: Infinity, sellerRatingCount: 1.5});
  assert.equal(actual.profileImageUrl, null);
  assert.equal(actual.followerCount, 0);
  assert.equal(actual.sellerRatingAvg, 0);
  assert.equal(actual.sellerRatingCount, 0);
  assert.equal(equalProjection(actual,{...actual,email:'private'}),false);
  assert.equal(equalProjection(actual,{...actual}),true);
});
