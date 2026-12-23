"
I say that a process of the tests is the one that draws the windows, in an image that has none.

	DsWindowsStub during: [ DsUserInterface isWaiting ]
"
Class {
	#name : 'DsWindowsStub',
	#superclass : 'NonInteractiveUIManager',
	#instVars : [
		'uiProcess'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'evaluating' }
DsWindowsStub class >> during: aBlock [

	| before stub |
	before := UIManager default.
	stub := self new.
	stub uiProcess: Processor activeProcess.
	UIManager default: stub.
	^ aBlock ensure: [ UIManager default: before ]
]

{ #category : 'ui process' }
DsWindowsStub >> defer: aBlock [

	self currentWorld defer: aBlock
]

{ #category : 'accessing' }
DsWindowsStub >> uiProcess [

	^ uiProcess
]

{ #category : 'accessing' }
DsWindowsStub >> uiProcess: aProcess [

	uiProcess := aProcess
]
