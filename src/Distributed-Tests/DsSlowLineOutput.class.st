"
I take a moment before I make a file, and before I give the files their names, as on a Windows machine where a scanner for viruses has one of them open.

	output := DsSlowLineOutput directory: directory distributedLocation.
	process := [ (DsJob pool: pool node: lines node output: output) writeFiles ] fork.
	output isNaming. ""true, when the tasks have ended""
"
Class {
	#name : 'DsSlowLineOutput',
	#superclass : 'DsLineOutput',
	#instVars : [
		'isNaming'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'files' }
DsSlowLineOutput >> createFileFor: aRun [
	"A task that is cancelled here takes its time too."

	[ 200 milliSeconds wait ] ensure: [ 200 milliSeconds wait ].
	^ super createFileFor: aRun
]

{ #category : 'initialization' }
DsSlowLineOutput >> initialize [

	super initialize.
	isNaming := false
]

{ #category : 'testing' }
DsSlowLineOutput >> isNaming [

	^ isNaming
]

{ #category : 'files' }
DsSlowLineOutput >> nameFiles: someNames [

	isNaming := true.
	200 milliSeconds wait.
	super nameFiles: someNames
]
