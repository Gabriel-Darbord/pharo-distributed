"
I am the work of a simple task: a block or a selector, and its arguments. A selector is sent to the first argument.

	(DsCall function: [ :a :b | a + b ] arguments: #( 1 2 )) runOn: nil.
	(DsCall function: #between:and: arguments: #( 2 1 3 )) runOn: nil
"
Class {
	#name : 'DsCall',
	#superclass : 'Object',
	#instVars : [
		'function',
		'arguments'
	],
	#category : 'Distributed-Tasks',
	#package : 'Distributed',
	#tag : 'Tasks'
}

{ #category : 'instance creation' }
DsCall class >> function: aBlockOrSelector arguments: aCollection [

	^ self new
		  setFunction: aBlockOrSelector arguments: aCollection asArray;
		  yourself
]

{ #category : 'accessing' }
DsCall >> label [

	^ function isSymbol
		  ifTrue: [ function ]
		  ifFalse: [ function printString ]
]

{ #category : 'running' }
DsCall >> runOn: aWorker [

	^ function isSymbol
		  ifTrue: [ arguments first perform: function withArguments: arguments allButFirst ]
		  ifFalse: [ function valueWithArguments: arguments ]
]

{ #category : 'initialization' }
DsCall >> setFunction: aBlockOrSelector arguments: anArray [

	function := aBlockOrSelector.
	arguments := anArray
]
