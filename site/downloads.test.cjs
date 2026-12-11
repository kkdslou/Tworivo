'use strict';
const assert = require('node:assert/strict');
const {selectRelease} = require('./downloads.js');
const repo = 'https://github.com/kkdslou/Tworivo/releases/download/';
function release(tag,names,extra={}){return {tag_name:tag,draft:false,assets:names.map(name=>({name,state:'uploaded',size:1000,browser_download_url:repo+tag+'/'+name})),...extra};}
const old=release('v0.24.0-linux-preview',['Tworivo-Linux-x86_64.AppImage']);
const current=release('v0.25.0-linux-preview',['Tworivo-Linux-x64.tar.gz','Tworivo-Linux-x86_64.AppImage']);
const fake=release('v9.0.0-linux-preview',['Tworivo-Linux-x86_64.AppImage'],{draft:true});
assert.equal(selectRelease([old,current,fake],'linux').asset.name,'Tworivo-Linux-x86_64.AppImage');
assert.deepEqual(selectRelease([old,current],'linux').version,[0,25,0]);
const next=release('v0.26.0-linux-preview',['Tworivo-Linux-x64.tar.gz']);
assert.equal(selectRelease([current,next],'linux').asset.name,'Tworivo-Linux-x64.tar.gz');
const win=release('v0.25.0-preview',['Tworivo-Setup.exe']);
assert.equal(selectRelease([win,current],'windows').asset.name,'Tworivo-Setup.exe');
assert.equal(selectRelease([win,current],'android'),undefined);
const bad=release('v0.99.0-preview',['Tworivo-Setup.exe']);bad.assets[0].browser_download_url='https://example.com/file.exe';
assert.deepEqual(selectRelease([win,bad],'windows').version,[0,25,0]);
console.log('Release selection tests passed.');
