"
I take the elements of one task, in the worker, and make its answer. An output opens me. #adder answers the block that takes an element, #finish what the task answers.
"
Class {
	#name : 'DsTarget',
	#superclass : 'Object',
	#instVars : [
		'output',
		'run'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsTarget class >> output: anOutput run: aRun [

	^ self new
		  setOutput: anOutput run: aRun;
		  yourself
]

{ #category : 'accessing' }
DsTarget >> adder [
	"Answer the block that takes an element."

	^ self subclassResponsibility
]

{ #category : 'operations' }
DsTarget >> finish [
	"Answer what the task answers. Every element has come."

	^ self subclassResponsibility
]

{ #category : 'operations' }
DsTarget >> open [
	"Prepare to take elements."

	
]

{ #category : 'initialization' }
DsTarget >> setOutput: anOutput run: aRun [

	output := anOutput.
	run := aRun.
	self open
]
