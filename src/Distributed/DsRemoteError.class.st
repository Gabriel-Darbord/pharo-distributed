"
I tell here an error that happened in a worker: the name of its class, its text, and its stack as text. The error itself stays there, because it holds the stack and all the stack refers to.

	[ (pool submit: [ 1 / 0 ]) value ]
		on: DsRemoteError
		do: [ :error | { error remoteClassName. error remoteText. error remoteStack } ]
"
Class {
	#name : 'DsRemoteError',
	#superclass : 'DsError',
	#instVars : [
		'remoteClassName',
		'remoteText',
		'remoteStack',
		'details',
		'workerName'
	],
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}

{ #category : 'converting' }
DsRemoteError class >> describe: anException upTo: aSelector [
	"Answer what a worker sends about an exception. The stack ends below the method of this name, which belongs to the worker and not to the task."

	^ {
		  anException class name asString.
		  (self textOf: anException).
		  (self stackOf: anException signalerContext upTo: aSelector).
		  anException distributedDetails }
]

{ #category : 'instance creation' }
DsRemoteError class >> from: anArray worker: aName [

	^ self new
		  setDescription: anArray worker: aName;
		  yourself
]

{ #category : 'private' }
DsRemoteError class >> lineOf: aContext [
	"Name the method a block was written in. The block has been sent here, so the context of that method is not on the stack, and Pharo 13 prints another one."

	^ [
		  aContext closure
			  ifNil: [ aContext printString ]
			  ifNotNil: [ :closure | '[ ] in ' , aContext methodClass name , '>>' , aContext selector ] ]
		  on: Error
		  do: [ :error | 'A context that cannot be printed' ]
]

{ #category : 'private' }
DsRemoteError class >> stackOf: aContext upTo: aSelector [

	| context count |
	context := aContext.
	count := 0.
	^ String streamContents: [ :stream |
			  [ context isNil or: [ context selector = aSelector or: [ count > 200 ] ] ] whileFalse: [
					  stream
						  nextPutAll: (self lineOf: context);
						  lf.
					  context := context sender.
					  count := count + 1 ] ]
]

{ #category : 'private' }
DsRemoteError class >> textOf: anException [

	^ [ (anException messageText ifNil: [ anException description ]) asString ]
		  on: Error
		  do: [ :error | 'The text of the error cannot be read: ' , error class name ]
]

{ #category : 'accessing' }
DsRemoteError >> details [
	"What the class of the error answered to #distributedDetails: nil for most."

	^ details
]

{ #category : 'accessing' }
DsRemoteError >> distributedDetails [

	^ details
]

{ #category : 'accessing' }
DsRemoteError >> remoteClassName [
	"The name of the class of the error in the worker."

	^ remoteClassName
]

{ #category : 'accessing' }
DsRemoteError >> remoteStack [
	"The stack of the error in the worker, one line for each method, the innermost first."

	^ remoteStack
]

{ #category : 'accessing' }
DsRemoteError >> remoteText [

	^ remoteText
]

{ #category : 'initialization' }
DsRemoteError >> setDescription: anArray worker: aName [

	remoteClassName := anArray first.
	remoteText := anArray second.
	remoteStack := anArray third.
	details := anArray fourth.
	workerName := aName.
	self messageText: (String streamContents: [ :stream |
				 stream
					 nextPutAll: remoteClassName;
					 nextPutAll: ' in ';
					 nextPutAll: workerName;
					 nextPutAll: ': ';
					 nextPutAll: remoteText ])
]

{ #category : 'accessing' }
DsRemoteError >> workerName [

	^ workerName
]
